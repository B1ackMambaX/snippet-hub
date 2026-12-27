#!/bin/bash
# Запускается таймером на ВМ. Первый аргумент — адрес образа с тегом production.
set -euo pipefail
image=${1:?Не указан образ API}

# Для временного токена сервисного аккаунта ВМ используем каталог в памяти.
DOCKER_CONFIG=$(mktemp -d /run/cr.XXXXXX)
export DOCKER_CONFIG
trap 'rm -rf "$DOCKER_CONFIG"' EXIT
curl --noproxy '*' -fsS --max-time 10 -H 'Metadata-Flavor: Google' \
    http://169.254.169.254/computeMetadata/v1/instance/service-accounts/default/token |
    jq -er .access_token | docker login cr.yandex --username iam --password-stdin

# Сначала скачиваем образ. Если реестр недоступен, текущий API продолжит работать.
docker pull "$image"
ref=$(docker image inspect -f '{{index .RepoDigests 0}}' "$image")
[[ $ref =~ @sha256:[0-9a-f]{64}$ ]]
current=$(docker inspect -f '{{.Config.Image}}:{{.State.Running}}' snippethub 2>/dev/null || true)
rejected=/var/lib/snippethub-rejected

if [[ $current == "$ref:true" ]]; then
    rm -f "$rejected"
    exit 0
fi

# После отката не останавливаем рабочий API каждую минуту ради той же версии.
if [[ $current == *:true && -f $rejected && $(<"$rejected") == "$ref" ]]; then
    exit 1
fi

if [[ -n $current ]]; then
    docker rm -f snippethub-old 2>/dev/null || true
    docker stop -t 15 snippethub
    docker rename snippethub snippethub-old
fi

start_api() {
    docker run -d --restart unless-stopped --name snippethub \
        --env-file /etc/snippethub.env -p 4000:4000 "$ref" || return 1
    curl -fsS --max-time 4 --retry 10 --retry-delay 3 --retry-all-errors \
        http://localhost:4000/health | jq -e '.status == "ok"'
}

if start_api; then
    docker rm snippethub-old 2>/dev/null || true
    rm -f "$rejected"
    docker image prune -f --filter until=24h
    exit 0
fi

# Если новая версия не запустилась, возвращаем предыдущий контейнер.
docker rm -f snippethub || true
if docker container inspect snippethub-old >/dev/null 2>&1; then
    docker rename snippethub-old snippethub
    docker start snippethub
    printf '%s\n' "$ref" > "$rejected"
fi
exit 1
