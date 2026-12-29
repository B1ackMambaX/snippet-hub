# Как развернуть SnippetHub в Yandex Cloud

## 1. Доступ к облаку

Нужны Terraform, YC CLI и доступ к репозиторию на GitHub.

Для всех операций Terraform используется один сервисный аккаунт — `snippethub-tf`. Он управляет ресурсами Yandex Cloud и хранит состояние Terraform в Object Storage.

Для нового стенда создайте приватный бакет с версионированием. Дайте `snippethub-tf` права на просмотр списка объектов, чтение и запись состояния, создание и удаление файла блокировки.

Укажите путь к авторизованному JSON-ключу `snippethub-tf` и имя бакета. Для доступа к Object Storage введите ID и секретную часть статического ключа **того же аккаунта**. Команды для Bash:

```bash
export YC_SERVICE_ACCOUNT_KEY_FILE="$HOME/.config/yc/snippethub-tf.json"
export TF_STATE_BUCKET='имя-приватного-бакета'
read -r -p 'ID статического ключа: ' AWS_ACCESS_KEY_ID
read -r -s -p 'Секретная часть ключа: ' AWS_SECRET_ACCESS_KEY
echo
export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
```

Храните ключи вне репозитория.

## 2. Запуск Terraform

Из корня проекта перейдите в `infrastructure`. Дальше все команды выполняются в этой папке.

```bash
cd infrastructure
cp -n terraform.tfvars.example terraform.tfvars
```

В `terraform.tfvars` укажите три значения:

- `cloud_id` — ID облака.
- `folder_id` — ID каталога проекта.
- `bucket_name` — уникальное имя **публичного бакета для фронтенда**. Terraform создаст его сам.

Проверьте конфигурацию и посмотрите, что изменится:

```bash
terraform init -backend-config="bucket=${TF_STATE_BUCKET:?}"
terraform validate
terraform plan -out=review.tfplan
```

Если в плане нет неожиданных удалений или замен, примените его:

```bash
terraform apply review.tfplan
rm review.tfplan
```

## 3. Настройка YDB и GitHub

**YDB.** Чтобы приложение могло изменять сниппеты, получите команду для выдачи прав:

```bash
terraform output -raw table_write_grant
```

Скопируйте результат в редактор YQL базы `snippethub-db`.

**GitHub.** Включите защиту ветки `main`. В Settings → Environments создайте окружение `production` и разрешите публикацию только из `main`.

Для аккаунта `snippethub-deploy` настройте [авторизацию через GitHub OIDC](https://yandex.cloud/ru/docs/iam/operations/wlif/authorization-with-github) с субъектом `repo:OWNER/REPO:environment:production`. Замените `OWNER/REPO` на владельца и имя репозитория. Выдайте аккаунту роль `container-registry.images.pusher` на реестр проекта.

Добавьте в `production` следующие значения:

| Раздел | Имя | Где взять |
|---|---|---|
| Variables | `REGISTRY_ID` | `terraform output -raw registry_id` |
| Variables | `FRONTEND_BUCKET` | `terraform output -raw bucket_name` |
| Variables | `YC_SERVICE_ACCOUNT_ID` | ID аккаунта `snippethub-deploy` |
| Secrets | `AWS_ACCESS_KEY_ID` | ID статического ключа для загрузки фронтенда |
| Secrets | `AWS_SECRET_ACCESS_KEY` | Секретная часть этого ключа |

Ключу GitHub нужен доступ только к бакету фронтенда. Ключи Terraform в GitHub не нужны.

## 4. Публикация приложения

Откройте **GitHub → Actions → Deploy → Run workflow**. Выберите ветку `main` и режим:

- `all` — опубликовать всё. Используйте при первом запуске.
- `frontend` — обновить только файлы в Object Storage.
- `backend` — отправить новый Docker-образ в Container Registry.

ВМ проверяет обновления примерно раз в минуту. После завершения Deploy подождите минуту и проверьте приложение.
