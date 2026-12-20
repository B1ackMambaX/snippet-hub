import { Driver } from "@ydbjs/core";
import { query } from "@ydbjs/query";
import { expect, test } from "vitest";
import { randomUUID } from "node:crypto";
import { connection, settings } from "../src/config.js";
import { YdbRepository } from "../src/snippets/ydb-repository.js";
import { service } from "../src/snippets/service.js";
test("no production fallback or DSN mixup", () => {
  expect(
    settings.safeParse({ NODE_ENV: "production", STORAGE_DRIVER: "json" })
      .success,
  ).toBe(false);
  expect(
    settings.safeParse({
      STORAGE_DRIVER: "ydb",
      YDB_ENDPOINT: "grpcs://example:2135/path",
      YDB_DATABASE: "/path",
    }).success,
  ).toBe(false);
});
async function openTestDatabase() {
  if (process.env.RUN_YDB_TEST === "local") {
    const driver = new Driver("grpc://localhost:2136/local");
    try {
      await driver.ready(AbortSignal.timeout(15000));
      await using sql = query(driver);
      await sql`CREATE TABLE IF NOT EXISTS snippets (id Utf8 NOT NULL, title Utf8, description Utf8, language Utf8, code Utf8, created_at Timestamp, updated_at Timestamp, PRIMARY KEY(id))`.timeout(
        10000,
      );
      return new YdbRepository(driver);
    } catch (e) {
      driver.close();
      // The SDK only includes top-level issue messages in Error.message.
      if (e instanceof Error && "issues" in e) {
        console.error("Local YDB schema setup:", JSON.stringify(e.issues, null, 2));
      }
      throw e;
    }
  }
  const cfg = connection.parse({
    YDB_ENDPOINT: process.env.TEST_YDB_ENDPOINT,
    YDB_DATABASE: process.env.TEST_YDB_DATABASE,
  });
  return YdbRepository.cloud(cfg.YDB_ENDPOINT, cfg.YDB_DATABASE);
}
test.skipIf(!["local", "yes"].includes(process.env.RUN_YDB_TEST ?? ""))(
  "YDB CRUD on a dedicated test database",
  async () => {
    const db = await openTestDatabase(),
      api = service(db);
    const id = randomUUID(),
      now = new Date().toISOString(),
      s = {
        id,
        title: "integration " + id,
        language: "html" as const,
        description: "",
        code: '\n <script>"Ё"</script>',
        createdAt: now,
        updatedAt: now,
      };
    try {
      await db.health();
      await db.create(s);
      expect(await db.get(id)).toEqual(s);
      expect(await api.list()).toContainEqual(s);
      expect(await api.update(id, { title: "changed" })).toMatchObject({
        ...s,
        title: "changed",
        updatedAt: expect.any(String),
      });
      expect(await db.delete(id)).toBe(true);
      expect(await api.update(id, { title: "absent" })).toBeUndefined();
      expect(await db.get(id)).toBeUndefined();
    } finally {
      try {
        await db.delete(id);
      } finally {
        await db.close();
      }
    }
  },
  60000,
);
