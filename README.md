# SnippetHub

[Пошаговый запуск в Yandex Cloud: Terraform и деплой через GitHub Actions](DEPLOYMENT.md)

CRUD сниппетов: React 19.3.1, Vite 8.4.4, TypeScript 5.9.3 и Express 5.3.0. Локально — JSON, в Yandex Cloud — Serverless YDB.

**Облако:** Terraform запускается только локально из `infrastructure/`. После создания инфраструктуры — GitHub Actions → Deploy → `all`, `frontend` или `backend`. Registry хранит только API; Vite публикуется напрямую в Object Storage. Релизы не пересоздают ВМ.

В `terraform.tfvars` укажите `cloud_id`, `folder_id` и `bucket_name`. Балансировщик открыт для всех по HTTP. Авторизации нет: любой посетитель может изменять и удалять записи. Используйте только тестовые данные.

## Проверка инфраструктуры

- `terraform validate` — проходит успешно.
- `terraform plan` — выполняется без ошибок.
- По README можно повторить развёртывание в новом окружении из общей конфигурации.

## Локальный запуск

Нужны Node.js 24.14.0 и npm. Откройте два терминала в корне проекта.

**Терминал 1 — backend**

```bash
cd backend
npm ci
test -f .env || cp .env.example .env
npm run dev
```

**Терминал 2 — frontend**

```bash
cd frontend
npm ci
npm run dev
```

Откройте http://localhost:5173.
