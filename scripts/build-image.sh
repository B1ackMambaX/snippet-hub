#!/usr/bin/env bash
# Публикует образ API. Только с флагом --deploy обновляет тег production для ВМ.
set -euo pipefail

if [[ $# -lt 2 || $# -gt 3 || ( $# -eq 3 && $3 != --deploy ) ]]; then
    echo "Использование: $0 <registry-id> <release-tag> [--deploy]" >&2
    exit 2
fi

registry_id=$1
tag=$2
if [[ ! $registry_id =~ ^[a-z0-9]{10,40}$ ]]; then
    echo 'Неверный идентификатор реестра.' >&2
    exit 2
fi
if [[ $tag == production || $tag == latest || ! $tag =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$ ]]; then
    echo 'Укажите тег релиза, например v1.0.0. Теги latest и production зарезервированы.' >&2
    exit 2
fi

repository="cr.yandex/$registry_id/snippethub"
tags=(--tag "$repository:$tag")
if [[ ${3:-} == --deploy ]]; then
    tags+=(--tag "$repository:production")
fi

docker buildx build --platform linux/amd64 --provenance=false \
    "${tags[@]}" --push "$(dirname "$0")/../backend"
