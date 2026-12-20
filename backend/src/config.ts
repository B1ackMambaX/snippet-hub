import { z } from "zod";
const base = z.object({
  NODE_ENV: z
    .enum(["development", "test", "production"])
    .default("development"),
  PORT: z.coerce.number().int().min(1).max(65535).default(4000),
});
export const connection = z.object({
  YDB_ENDPOINT: z
    .string()
    .regex(/^[a-zA-Z0-9.-]+:2135$/, "Ожидается host:2135 без схемы и пути"),
  YDB_DATABASE: z
    .string()
    .regex(/^\/[a-zA-Z0-9_/-]+$/, "Ожидается абсолютный путь базы"),
});
export const settings = z
  .discriminatedUnion("STORAGE_DRIVER", [
    base.extend({
      STORAGE_DRIVER: z.literal("json"),
      JSON_DB_PATH: z.string().min(1).default(".data/snippets.json"),
    }),
    base.extend({ STORAGE_DRIVER: z.literal("ydb"), ...connection.shape }),
  ])
  .refine(
    (v) => v.NODE_ENV !== "production" || v.STORAGE_DRIVER === "ydb",
    "В production требуется STORAGE_DRIVER=ydb",
  );
