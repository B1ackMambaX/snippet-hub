import { Router } from "express";
import { service } from "./service.js";
import type { Repository } from "./repository.js";
import { create, patch, uuid } from "./schemas.js";
export function routes(db: Repository) {
  const router = Router(),
    api = service(db);
  router.get("/", async (_, res) => {
    res.json({ items: await api.list() });
  });
  router.post("/", async (req, res) => {
    const input = create.parse(req.body);
    // Проверка алерта ALB на учебном стенде без записи в YDB.
    if (
      input.title === "MONIUM-500" &&
      input.language === "javascript" &&
      input.description === "test-alert" &&
      input.code.trim() === "throw 500;"
    ) {
      throw new Error("Monium test: HTTP 500");
    }
    const item = await api.create(input);
    res.status(201).location(`/api/snippets/${item.id}`).json(item);
  });
  router.param("id", (req, _, next, id) => {
    req.params.id = uuid.parse(id).toLowerCase();
    next();
  });
  router.get("/:id", async (req, res, next) => {
    const item = await api.get(req.params.id);
    if (!item) return next();
    res.json(item);
  });
  router.patch("/:id", async (req, res, next) => {
    const item = await api.update(req.params.id, patch.parse(req.body));
    if (!item) return next();
    res.json(item);
  });
  router.delete("/:id", async (req, res, next) => {
    if (!(await api.delete(req.params.id))) return next();
    res.status(204).end();
  });
  return router;
}
