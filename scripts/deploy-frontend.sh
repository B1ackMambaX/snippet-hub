#!/usr/bin/env bash
# Публикует готовую сборку Vite в Object Storage.
set -euo pipefail

if [[ $# -ne 1 || ! $1 =~ ^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$ ]]; then
    echo "Использование: $0 <имя-бакета>" >&2
    exit 2
fi
bucket=$1
cd "$(dirname "$0")/../frontend/dist"
if [[ ! -f index.html || -L index.html || ! -d assets || -L assets ]]; then
    echo 'Нужны index.html и каталог assets без символических ссылок.' >&2
    exit 1
fi

export AWS_PAGER=''
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
s3() {
    aws --region ru-central1 --endpoint-url https://storage.yandexcloud.net s3api "$@"
}

upload() {
    local file=$1 type=$2 cache=$3 headers
    s3 put-object --bucket "$bucket" --key "$file" --body "$file" \
        --content-type "$type" --cache-control "$cache" >/dev/null

    # Проверяем, какие заголовки получит браузер.
    headers=$(s3 head-object --bucket "$bucket" --key "$file" \
        --query '[ContentType, CacheControl]' --output text)
    if [[ $headers != "$type"$'\t'"$cache" ]]; then
        echo "Неверные заголовки объекта: $file" >&2
        exit 1
    fi
    echo "Загружен и проверен: $file"
}

# Кешируем на год только файлы с хешем сборки в имени.
for file in assets/*; do
    if [[ ! -f $file || -L $file || ! $file =~ ^assets/[a-zA-Z0-9_-]+-[a-zA-Z0-9_-]{8,}\.[a-z0-9]+$ ]]; then
        echo "Неожиданный файл в сборке: $file" >&2
        exit 1
    fi
    case "$file" in
        *.js)    type=application/javascript ;;
        *.css)   type=text/css ;;
        *.svg)   type=image/svg+xml ;;
        *.woff)  type=font/woff ;;
        *.woff2) type=font/woff2 ;;
        *.ttf)   type=font/ttf ;;
        *.eot)   type=application/vnd.ms-fontobject ;;
        *) echo "Неподдерживаемый тип файла: $file" >&2; exit 1 ;;
    esac
    upload "$file" "$type" 'public,max-age=31536000,immutable'
done

# Переключаем сайт на новую версию только после загрузки всех ресурсов.
upload index.html 'text/html; charset=utf-8' 'no-cache'
