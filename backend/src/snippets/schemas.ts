import { z } from "zod";
export const uuid = z.uuidv4();
const fields = z.strictObject({
  title: z.string().trim().min(1, "Укажите название").max(120),
  description: z.string().max(500),
  language: z.enum([
    "javascript",
    "typescript",
    "python",
    "java",
    "csharp",
    "go",
    "sql",
    "bash",
    "html",
    "css",
    "json",
    "plaintext",
  ]),
  code: z
    .string()
    .max(50000)
    .refine((v) => !!v.trim(), "Укажите код"),
});
export const create = fields.extend({
  description: fields.shape.description.default(""),
});
export const patch = fields
  .partial()
  .refine((v) => Object.keys(v).length > 0, "Нужны поля для изменения");
export const record = fields.extend({
  id: uuid,
  createdAt: z.iso.datetime(),
  updatedAt: z.iso.datetime(),
});
