#!/usr/bin/env bash
# Два разных запуска Deploy: подготовка плана и явное подтверждение через apply.
set -euo pipefail
umask 077

fail() { echo "$*" >&2; exit 1; }

: "${YC_TOKEN:?}" "${YC_CLOUD_ID:?}" "${YC_FOLDER_ID:?}" "${FRONTEND_BUCKET:?}"
: "${TF_STATE_BUCKET:?}" "${AWS_ACCESS_KEY_ID:?}" "${AWS_SECRET_ACCESS_KEY:?}"
: "${GITHUB_SHA:?}" "${GITHUB_RUN_ID:?}" "${RUNNER_TEMP:?}" "${TARGET:?}"
[[ $TF_STATE_BUCKET != "$FRONTEND_BUCKET" ]] || fail 'Для state нужен отдельный приватный бакет.'
[[ ${GITHUB_RUN_ATTEMPT:?} == 1 ]] || fail 'Вместо Re-run jobs запустите новый Deploy.'

export TF_IN_AUTOMATION=true AWS_DEFAULT_REGION=ru-central1 AWS_PAGER=''
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
export TF_VAR_cloud_id="$YC_CLOUD_ID" TF_VAR_folder_id="$YC_FOLDER_ID"
export TF_VAR_bucket_name="$FRONTEND_BUCKET" TF_VAR_public_http=true

workdir=$(mktemp -d "$RUNNER_TEMP/snippethub.XXXXXXXX")
trap 'rm -rf "$workdir"' EXIT
plan="$workdir/release.tfplan"

tf() { terraform -chdir=infrastructure "$@"; }
s3() { aws --endpoint-url https://storage.yandexcloud.net s3api "$@"; }

# Реестр и доступ к таблице готовятся один раз до первого запуска ВМ.
bootstrap_info() {
    local registry runtime grant
    registry=$(tf output -raw registry_id)
    runtime=$(tf output -raw runtime_sa)
    grant=$(tf output -raw table_write_grant)
    {
        echo '### Перед первым full'
        echo 'Проверьте права runtime SA. Команды ниже не выполнялись автоматически.'
        echo '```'
        echo "yc container registry add-access-binding --id $registry --role container-registry.images.puller --service-account-id $runtime"
        echo "$grant"
        echo '```'
    } >> "$GITHUB_STEP_SUMMARY"
}

publish_image() {
    local registry=$1
    export DOCKER_CONFIG="$workdir/docker"
    mkdir -m 700 "$DOCKER_CONFIG"
    printf '%s' "$YC_TOKEN" | docker login cr.yandex --username iam --password-stdin >&2
    ./scripts/build-image.sh "$registry" "$GITHUB_SHA-$GITHUB_RUN_ID"
}

prepare_plan() {
    local registry image status checksum key
    local options=()
    if [[ $TARGET == bootstrap ]]; then
        options=(-target=module.registry
                 -target=module.app.yandex_ydb_table.snippets
                 -target=module.app.yandex_ydb_database_iam_member.read)
    else
        registry=$(tf output -raw registry_id)
        tf state list > "$workdir/resources"
        grep -Fxq 'module.app.yandex_ydb_table.snippets' "$workdir/resources" || fail 'Сначала выполните bootstrap.'
        grep -Fxq 'module.app.yandex_ydb_database_iam_member.read' "$workdir/resources" || fail 'Проверьте права YDB.'
        if [[ $TARGET == infrastructure ]]; then
            image=$(tf output -raw backend_image)
        else
            image=$(publish_image "$registry")
        fi
        [[ $image == "cr.yandex/$registry/snippethub@sha256:"* ]] || fail 'Нет образа. Сначала выполните full.'
        options=("-var=backend_image=$image")
        printf "Образ: \`%s\`\n" "$image" >> "$GITHUB_STEP_SUMMARY"
    fi

    # Полный план содержит данные состояния. В журнал выводим только сводку.
    status=0
    tf plan -input=false -lock-timeout=60s -detailed-exitcode "${options[@]}" -out="$plan" >/dev/null || status=$?
    case $status in
        0)
            echo 'Изменений нет. Apply не нужен.' >> "$GITHUB_STEP_SUMMARY"
            if [[ $TARGET == bootstrap ]]; then bootstrap_info; fi
            if [[ $TARGET == full ]]; then echo 'Для публикации сайта запустите frontend.' >> "$GITHUB_STEP_SUMMARY"; fi
            return 0 ;;
        2) ;;
        *) fail 'Не удалось подготовить план Terraform.' ;;
    esac

    key="plans/$GITHUB_SHA/$TARGET-$GITHUB_RUN_ID.tfplan"
    checksum=$(sha256sum "$plan" | cut -d' ' -f1)
    s3 put-object --bucket "$TF_STATE_BUCKET" --key "$key" --body "$plan" >/dev/null
    {
        echo "### $TARGET · $GITHUB_SHA"
        echo '```'
        tf show -json "$plan" | jq -r '
            .resource_changes[]? | select(.change.actions != ["no-op"]) |
            "\(.address): \(.change.actions | join(" → "))"'
        echo '```'
        echo 'Проверьте полный план, стоимость, IAM и замены. При замене ВМ будет простой.'
        echo 'Стенд без авторизации: публичный HTTP для всех IPv4.'
        printf "Закрытый план: \`%s\`\n\n" "$key"
        printf "Для подтверждения в течение часа: Deploy → apply → approval: \`%s:%s:%s\`\n" "$TARGET" "$GITHUB_RUN_ID" "$checksum"
    } >> "$GITHUB_STEP_SUMMARY"
}

wait_for_api() {
    local url
    url=$(tf output -raw frontend_url)
    [[ $url =~ ^http://[0-9.]+$ ]] || fail 'Неожиданный адрес ALB.'
    echo "Адрес стенда: $url" >> "$GITHUB_STEP_SUMMARY"
    for _ in {1..40}; do
        if curl -fs --max-time 5 "$url/health" | jq -e '.status == "ok"' >/dev/null; then
            return 0
        fi
        sleep 10
    done
    fail 'Terraform применён, но API не готов. Проверьте target ALB, Docker и YDB. Не применяйте план повторно.'
}

apply_reviewed_plan() {
    local pattern target run_id checksum key modified created now
    pattern='^(bootstrap|full|backend|infrastructure):([1-9][0-9]*):([a-f0-9]{64})$'
    [[ ${APPROVAL:-} =~ $pattern ]] || fail 'Скопируйте полный код подтверждения из Summary.'
    target=${BASH_REMATCH[1]}
    run_id=${BASH_REMATCH[2]}
    checksum=${BASH_REMATCH[3]}

    # Другой коммит main не сможет получить план по этому ключу.
    key="plans/$GITHUB_SHA/$target-$run_id.tfplan"
    modified=$(s3 get-object --bucket "$TF_STATE_BUCKET" --key "$key" \
        --query LastModified --output text "$plan")
    printf '%s  %s\n' "$checksum" "$plan" | sha256sum --check -
    created=$(node -p 'Math.floor(Date.parse(process.argv[1]) / 1000)' "$modified")
    [[ $created =~ ^[0-9]+$ ]] || fail 'Не удалось определить время создания плана.'
    now=$(date +%s)
    (( created <= now && now - created < 3600 )) || fail 'План устарел. Подготовьте новый.'
    tf show -json "$plan" | jq -e '
        .variables.cloud_id.value == env.YC_CLOUD_ID and
        .variables.folder_id.value == env.YC_FOLDER_ID and
        .variables.bucket_name.value == env.FRONTEND_BUCKET' >/dev/null || fail 'Параметры стенда изменились.'

    # Только сохранённый план. Terraform также проверяет версию и lineage state.
    tf apply -input=false -lock-timeout=60s "$plan" >/dev/null
    if [[ $target == bootstrap ]]; then
        bootstrap_info
    else
        wait_for_api
        if [[ $target == full ]]; then echo 'publish_frontend=true' >> "$GITHUB_OUTPUT"; fi
    fi
}

tf init -input=false -lockfile=readonly -backend-config="bucket=$TF_STATE_BUCKET"
case $TARGET in
    bootstrap|full|backend|infrastructure) prepare_plan ;;
    apply) apply_reviewed_plan ;;
    *) fail 'Неизвестный режим Deploy.' ;;
esac
