# SnippetHub — локальный запуск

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
