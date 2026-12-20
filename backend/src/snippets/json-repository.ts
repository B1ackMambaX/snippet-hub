import { mkdir, readFile, rename, writeFile, rm } from "node:fs/promises";
import { dirname } from "node:path";
import { randomUUID } from "node:crypto";
import { Unavailable, type Repository } from "./repository.js";
import type { Snippet, Changes } from "./model.js";
import { record } from "./schemas.js";
export class JsonRepository implements Repository {
  private queue = Promise.resolve();
  constructor(private path: string) {}
  private run<T>(op: (rows: Snippet[]) => T, write = false) {
    const result = this.queue.then(async () => {
      try {
        await mkdir(dirname(this.path), { recursive: true });
        const text = await readFile(this.path, "utf8").catch((e) => {
          if (e.code === "ENOENT") return "[]";
          throw e;
        });
        const rows = record.array().parse(JSON.parse(text));
        const value = op(rows);
        if (write) {
          const temp = this.path + "." + randomUUID();
          try {
            await writeFile(temp, JSON.stringify(rows), { mode: 0o600 });
            await rename(temp, this.path);
          } finally {
            await rm(temp, { force: true });
          }
        }
        return value;
      } catch {
        throw new Unavailable();
      }
    });
    this.queue = result.then(
      () => {},
      () => {},
    );
    return result;
  }
  list() {
    return this.run((rows) => rows);
  }
  get(id: string) {
    return this.run((rows) => rows.find((r) => r.id === id));
  }
  create(item: Snippet) {
    return this.run((rows) => {
      rows.push(item);
    }, true);
  }
  update(id: string, patch: Changes) {
    return this.run((rows) => {
      const row = rows.find((r) => r.id === id);
      if (row) return Object.assign(row, patch);
    }, true);
  }
  delete(id: string) {
    return this.run((rows) => {
      const i = rows.findIndex((r) => r.id === id);
      if (i < 0) return false;
      rows.splice(i, 1);
      return true;
    }, true);
  }
  health() {
    return this.run(() => {});
  }
  close() {
    return this.queue;
  }
}
