import type { z } from "zod";
import type { create, record } from "./schemas.js";
export type Snippet = z.infer<typeof record>;
export type Input = z.infer<typeof create>;
export type Changes = Partial<Input> & { updatedAt: string };
