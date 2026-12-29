import { beforeEach, afterEach, test, expect } from "vitest";
import { mkdtemp, rm, writeFile, readFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { randomUUID } from "node:crypto";
import request from "supertest";
import { app } from "../src/app.js";
import { JsonRepository } from "../src/snippets/json-repository.js";
let dir: string, file: string, http: ReturnType<typeof request>;
const url = "/api/snippets",
  data = {
    title: "  Ёж  ",
    language: "html",
    code: '  "🐈"\n<script>alert(1)</script>  ',
  };
beforeEach(async () => {
  dir = await mkdtemp(tmpdir() + "/hub-");
  file = dir + "/db";
  http = request(app(new JsonRepository(file)));
});
afterEach(() => rm(dir, { recursive: true, force: true }));
test("Monium: test POST returns 500 without saving a snippet", async () => {
  const payload = {
    title: "MONIUM-500",
    language: "javascript",
    description: "test-alert",
    code: "throw 500;",
  };
  await http.post(url).send(payload).expect(500, {
    error: { code: "INTERNAL_ERROR", message: "Ошибка сервера" },
  });
  await http.get(url).expect(200, { items: [] });
  await http.get("/health").expect(200, { status: "ok" });
  await http.post(url).send({ ...payload, description: "" }).expect(201);
});
test("CRUD across restart", async () => {
  await http.get("/health").expect(200, { status: "ok" });
  await http.get(url).expect(200, { items: [] });
  const { body, headers } = await http.post(url).send(data).expect(201);
  expect(body).toEqual({
    ...data,
    title: "Ёж",
    description: "",
    id: expect.stringMatching(/^.{14}4.{21}$/),
    createdAt: new Date(body.updatedAt).toISOString(),
    updatedAt: body.createdAt,
  });
  const path = url + "/" + body.id;
  expect(headers.location).toBe(path);
  await request(app(new JsonRepository(file)))
    .get(path)
    .expect(200, body);
  const updated = await http
    .patch(path)
    .send({ description: "test" })
    .expect(200);
  expect(updated.body).toEqual({
    ...body,
    description: "test",
    updatedAt: expect.any(String),
  });
  await http.delete(path).expect(204);
  await http.get(path).expect(404);
  await http.delete(path).expect(404);
  await http.patch(path).send({ code: "x" }).expect(404);
  await http.get(url).expect(200, { items: [] });
});
test("input boundaries", async () => {
  for (const field of [
    { title: " " },
    { title: "a".repeat(121) },
    { description: "a".repeat(501) },
    { language: "bad" },
    { id: randomUUID() },
    { createdAt: "" },
    { code: "\n" },
    { code: "x".repeat(50001) },
  ])
    await http
      .post(url)
      .send({ ...data, ...field })
      .expect(400);
  for (const patch of [{}, { updatedAt: "x" }, { extra: true }])
    await http
      .patch(url + "/" + randomUUID())
      .send(patch)
      .expect(400);
  await http.get(url + "/bad").expect(400);
  await http.post(url).type("json").send("{").expect(400);
  await http
    .post(url)
    .send({ code: "x".repeat(524288) })
    .expect(413);
  await http.get("/api/missing").expect("Content-Type", /json/).expect(404);
});
test("corruption is not overwritten or disclosed", async () => {
  await writeFile(file, "secret");
  await http.post(url).send(data).expect(503);
  const res = await http.get("/health").expect(503);
  expect(res.text).not.toMatch(/secret|stack/);
  expect(await readFile(file, "utf8")).toBe("secret");
});
test("concurrent writes persist in order of last update", async () => {
  await Promise.all(
    Array.from({ length: 8 }, () => http.post(url).send(data).expect(201)),
  );
  const {
    body: { items },
  } = await http.get(url);
  expect(items).toHaveLength(8);
  for (let i = 1; i < items.length; i++) {
    const a = items[i - 1],
      b = items[i];
    expect(
      a.updatedAt > b.updatedAt || (a.updatedAt === b.updatedAt && a.id < b.id),
    ).toBe(true);
  }
});
