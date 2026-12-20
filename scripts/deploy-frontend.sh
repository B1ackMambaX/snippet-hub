#!/usr/bin/env bash
# Публикует готовую сборку frontend/dist в Yandex Object Storage.
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Использование: $0 <bucket-name>" >&2
    exit 2
fi

bucket=$1
if [[ ! $bucket =~ ^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$ ]]; then
    echo 'Имя бакета: 3–63 строчные латинские буквы, цифры или дефисы. Дефис допустим только внутри имени.' >&2
    exit 2
fi

for tool in aws jq; do
    if ! command -v "$tool" >/dev/null; then
        echo "Не найдена команда: $tool" >&2
        exit 1
    fi
done

script_dir=$(cd "$(dirname "$0")" && pwd)
dist_dir="$script_dir/../frontend/dist"
if [[ ! -d $dist_dir ]]; then
    echo 'Нет сборки frontend/dist. Выполните npm run build в frontend/.' >&2
    exit 1
fi
cd "$dist_dir"

if [[ ! -f index.html || -L index.html || ! -d assets || -L assets ]]; then
    echo 'В сборке нужны файл index.html и каталог assets без символических ссылок.' >&2
    exit 1
fi

# Используем S3-совместимый API Yandex Object Storage без интерактивного вывода.
export AWS_PAGER=''
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required

s3() {
    aws --region ru-central1 \
        --endpoint-url https://storage.yandexcloud.net \
        s3api "$@"
}

# Разрешаем только известные форматы ресурсов с хешем Vite в имени.
asset_content_type() {
    local file=$1
    local filename_pattern='^assets/[a-zA-Z0-9_-]+-[a-zA-Z0-9_-]{8,}\.[a-z0-9]+$'

    if [[ ! -f $file || -L $file || ! $file =~ $filename_pattern ]]; then
        echo "Неожиданный файл в сборке: $file" >&2
        return 1
    fi

    case "${file##*.}" in
        js)    echo 'application/javascript' ;;
        css)   echo 'text/css' ;;
        svg)   echo 'image/svg+xml' ;;
        woff)  echo 'font/woff' ;;
        woff2) echo 'font/woff2' ;;
        ttf)   echo 'font/ttf' ;;
        eot)   echo 'application/vnd.ms-fontobject' ;;
        *)
            echo "Неподдерживаемый тип файла: $file" >&2
            return 1
            ;;
    esac
}

upload_file() {
    local file=$1
    local content_type=$2
    local cache_control=$3

    s3 put-object \
        --bucket "$bucket" \
        --key "$file" \
        --body "$file" \
        --content-type "$content_type" \
        --cache-control "$cache_control" >/dev/null

    # Проверяем заголовки, которые получит браузер при загрузке объекта.
    if ! s3 head-object --bucket "$bucket" --key "$file" --output json |
        jq -e --arg type "$content_type" --arg cache "$cache_control" \
            '.ContentType == $type and .CacheControl == $cache' >/dev/null; then
        echo "Не удалось подтвердить Content-Type и Cache-Control для $file" >&2
        return 1
    fi

    echo "Загружен и проверен: $file"
}

# При изменении содержимого Vite меняет имя файла, поэтому кешируем на год.
for file in assets/*; do
    content_type=$(asset_content_type "$file")
    upload_file "$file" "$content_type" 'public,max-age=31536000,immutable'
done

# Переключаем сайт на новую версию только после проверки всех ресурсов.
# Старые файлы остаются в бакете для уже открытых страниц.
upload_file index.html 'text/html; charset=utf-8' 'no-cache'
