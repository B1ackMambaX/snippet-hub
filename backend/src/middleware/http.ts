import { randomUUID } from "node:crypto";
import type { RequestHandler, ErrorRequestHandler } from "express";
import { ZodError } from "zod";
import { Unavailable } from "../snippets/repository.js";
export const log: RequestHandler = (req, res, next) => {
  const start = performance.now(),
    request_id = randomUUID();
  res.setHeader("X-Request-ID", request_id);
  res.on("finish", () =>
    console.info(
      JSON.stringify({
        timestamp: new Date().toISOString(),
        level: res.statusCode >= 500 ? "error" : "info",
        request_id,
        method: req.method,
        route: req.route
          ? req.route.path === "/health"
            ? "/health"
            : "/api/snippets" + req.route.path
          : "unknown",
        status: res.statusCode,
        duration_ms: Math.round(performance.now() - start),
      }),
    ),
  );
  next();
};
export const missing: RequestHandler = (_, res) => {
  res.status(404).json({ error: { code: "NOT_FOUND", message: "Не найдено" } });
};
// Express распознаёт обработчик ошибок по четырём аргументам.
export const errors: ErrorRequestHandler = (err, _, res, next) => {
  if (res.headersSent) return next(err);
  const send = (
    status: number,
    code: string,
    message: string,
    details?: unknown,
  ) => res.status(status).json({ error: { code, message, details } });
  if (err instanceof ZodError)
    return send(
      400,
      "VALIDATION_ERROR",
      "Некорректные данные",
      err.issues.map((i) => ({ field: i.path.join("."), message: i.message })),
    );
  if (err instanceof Unavailable)
    return send(503, "UNAVAILABLE", "Хранилище недоступно");
  if (err.status === 413)
    return send(413, "TOO_LARGE", "Слишком большой запрос");
  if (err.status >= 400 && err.status < 500)
    return send(400, "BAD_REQUEST", "Некорректный запрос");
  send(500, "INTERNAL_ERROR", "Ошибка сервера");
};
