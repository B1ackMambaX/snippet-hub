import express from "express";
import helmet from "helmet";
import { routes } from "./snippets/routes.js";
import { log, errors, missing } from "./middleware/http.js";
import { Unavailable, type Repository } from "./snippets/repository.js";
export function app(db: Repository) {
  const api = express().use(log, helmet(), express.json({ limit: 512 * 1024 }));
  api.get("/health", async (_, res) => {
    let timer: NodeJS.Timeout | undefined;
    try {
      await Promise.race([
        db.health(),
        new Promise((_, reject) => {
          timer = setTimeout(reject, 1500);
        }),
      ]);
      res.json({ status: "ok" });
    } catch {
      throw new Unavailable();
    } finally {
      clearTimeout(timer);
    }
  });
  return api.use("/api/snippets", routes(db)).use(missing, errors);
}
