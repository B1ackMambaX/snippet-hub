#!/usr/bin/env bash
# Только повторные релизы после ручного создания реестра, таблицы и выдачи прав.
set -euo pipefail
umask 077

: "${TF_STATE_BUCKET:?}" "${AWS_ACCESS_KEY_ID:?}" "${AWS_SECRET_ACCESS_KEY:?}" "${YC_TOKEN:?}"
: "${GITHUB_SHA:?}" "${GITHUB_RUN_ID:?}" "${GITHUB_RUN_ATTEMPT:?}" "${RUNNER_TEMP:?}"
export TF_IN_AUTOMATION=true AWS_REQUEST_CHECKSUM_CALCULATION=when_required
export AWS_PAGER='' AWS_DEFAULT_REGION=ru-central1

cd infrastructure
plan_file="$RUNNER_TEMP/release.tfplan"
inputs="$RUNNER_TEMP/release.tfvars.json"
trap 'rm -f "$inputs" "$plan_file"' EXIT
# При повторном запуске jobs нужен новый план и новое подтверждение.
plan_key="plans/$GITHUB_RUN_ID/$GITHUB_RUN_ATTEMPT/$GITHUB_SHA.tfplan"

s3() {
    aws --endpoint-url https://storage.yandexcloud.net s3api "$@"
}

init() {
    terraform init -input=false -lockfile=readonly -backend-config="bucket=$TF_STATE_BUCKET"
}

create_plan() {
    init
    # Не разворачиваем второй стенд в случайно выбранном пустом state.
    local registry image status checksum
    registry=$(terraform output -raw registry_id)
    [[ $registry == "${REGISTRY_ID:?}" ]] || { echo 'Registry не совпадает с Terraform state.' >&2; exit 1; }
    terraform state list | grep -Fx 'module.app.yandex_ydb_table.snippets' >/dev/null
    terraform state list | grep -Fx 'module.app.yandex_ydb_database_iam_member.read' >/dev/null

    if [[ ${RELEASE_TARGET:?} == infrastructure ]]; then
        image=$(terraform output -raw backend_image)
    else
        image=${NEW_IMAGE:?Missing digest from registry job}
    fi
    [[ $image == "cr.yandex/$registry/snippethub@sha256:"* ]] || { echo 'Не задан digest образа.' >&2; exit 1; }
    jq -e --arg image "$image" --arg state "$TF_STATE_BUCKET" --arg bucket "${FRONTEND_BUCKET:?}" '
        select(.bucket_name == $bucket and .bucket_name != $state) | .backend_image = $image
    ' <<< "${TF_INPUTS:?}" > "$inputs"

    # Полный вывод плана может содержать чувствительные данные.
    status=0
    terraform plan -input=false -lock-timeout=60s -detailed-exitcode \
        -var-file="$inputs" -out="$plan_file" >/dev/null || status=$?
    case $status in
        0) echo 'changes=false' >> "$GITHUB_OUTPUT"; echo 'Изменений нет.'; return ;;
        2) ;;
        *) echo 'Не удалось построить план.' >&2; exit "$status" ;;
    esac

    checksum=$(sha256sum "$plan_file" | cut -d' ' -f1)
    {
        echo "### Terraform: $GITHUB_SHA"
        echo "Образ: \`$image\`"
        if jq -e '.public_http == true' "$inputs" >/dev/null; then
            echo '**Публичный HTTP: любой пользователь интернета сможет читать, изменять и удалять данные.**'
        else
            echo 'HTTP ограничен указанными в плане диапазонами IPv4.'
        fi
        echo '```'
        terraform show -json "$plan_file" | jq -r '
            .resource_changes[]? | select(.change.actions != ["no-op"]) |
            "\(.address): \(.change.actions | join(" → "))"'
        echo '```'
        echo "Закрытый план: \`$plan_key\`, SHA-256: \`$checksum\`."
        echo 'Проверьте полный план, стоимость, доступ и замены. Замена ВМ прервёт работу API.'
    } >> "$GITHUB_STEP_SUMMARY"

    s3 put-object --bucket "$TF_STATE_BUCKET" --key "$plan_key" --body "$plan_file" >/dev/null
    {
        echo 'changes=true'
        echo "checksum=$checksum"
        echo "expires=$(($(date +%s) + 3600))"
    } >> "$GITHUB_OUTPUT"
}

apply_reviewed_plan() {
    if [[ ! ${PLAN_EXPIRES:-} =~ ^[0-9]+$ || $(date +%s) -ge $PLAN_EXPIRES ]]; then
        echo 'План устарел. Запустите новый релиз.' >&2
        exit 1
    fi
    init
    s3 get-object --bucket "$TF_STATE_BUCKET" --key "$plan_key" "$plan_file" >/dev/null
    printf '%s  %s\n' "${PLAN_CHECKSUM:?}" "$plan_file" | sha256sum --check -
    terraform apply -input=false -lock-timeout=60s "$plan_file" >/dev/null
    printf 'Адрес стенда: %s\n' "$(terraform output -raw frontend_url)" >> "$GITHUB_STEP_SUMMARY"
}

case ${1:-} in
    plan) create_plan ;;
    apply) apply_reviewed_plan ;;
    *) echo 'Использование: terraform-release.sh plan|apply' >&2; exit 2 ;;
esac
