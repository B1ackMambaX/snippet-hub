#!/usr/bin/env bash
# Собирает backend и публикует образ в Yandex Container Registry.
# Саму ВМ обновляет Terraform, а не этот скрипт.
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Использование: $0 <registry-id> <release-tag>" >&2
    exit 2
fi

registry_id=$1
release_tag=$2

if [[ ! $registry_id =~ ^[a-z0-9]{10,40}$ ]]; then
    echo 'ID реестра должен содержать 10–40 строчных латинских букв или цифр.' >&2
    exit 2
fi

if [[ $release_tag == latest || ! $release_tag =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$ ]]; then
    echo 'Укажите тег релиза, например v1.0.0. Тег latest запрещён.' >&2
    exit 2
fi

for tool in docker jq; do
    if ! command -v "$tool" >/dev/null; then
        echo "Не найдена команда: $tool" >&2
        exit 1
    fi
done

script_dir=$(cd "$(dirname "$0")" && pwd)
repository="cr.yandex/$registry_id/snippethub"

# Buildx запишет digest опубликованного образа во временный файл.
metadata_file=$(mktemp)
trap 'rm -f "$metadata_file"' EXIT

build_and_push() {
    docker buildx build \
        --platform linux/amd64 \
        --provenance=false \
        --tag "$repository:$release_tag" \
        --metadata-file "$metadata_file" \
        --push \
        "$script_dir/../backend"
}

read_digest() {
    jq -er '
        .["containerimage.digest"]
        | strings
        | select(test("^sha256:[0-9a-f]{64}$"))
    ' "$metadata_file"
}

# В stdout оставляем только значение backend_image для Terraform.
build_and_push >&2
if ! digest=$(read_digest); then
    echo 'В метаданных Buildx нет корректного SHA-256 digest образа.' >&2
    exit 1
fi

printf '%s@%s\n' "$repository" "$digest"
