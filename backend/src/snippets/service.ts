import { randomUUID } from "node:crypto";
import type { Repository } from "./repository.js";
import type { Input } from "./model.js";
export function service(db: Repository) {
  return {
    async list() {
      return (await db.list()).sort(
        (a, b) =>
          b.updatedAt.localeCompare(a.updatedAt) || a.id.localeCompare(b.id),
      );
    },
    get: (id: string) => db.get(id),
    async create(data: Input) {
      const now = new Date().toISOString();
      const item = {
        ...data,
        id: randomUUID(),
        createdAt: now,
        updatedAt: now,
      };
      await db.create(item);
      return item;
    },
    update: (id: string, data: Partial<Input>) =>
      db.update(id, { ...data, updatedAt: new Date().toISOString() }),
    delete: (id: string) => db.delete(id),
  };
}
