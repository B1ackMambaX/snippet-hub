import { app } from "./app.js";
import { settings } from "./config.js";
import { YdbRepository } from "./snippets/ydb-repository.js";
import { JsonRepository } from "./snippets/json-repository.js";
const parsed = settings.safeParse(process.env);
if (!parsed.success) {
  console.error(
    JSON.stringify({
      event: "invalid_config",
      fields: parsed.error.issues.map((i) => [i.path, i.message]),
    }),
  );
  process.exit(1);
}
const config = parsed.data;
const db =
  config.STORAGE_DRIVER === "ydb"
    ? YdbRepository.cloud(config.YDB_ENDPOINT, config.YDB_DATABASE)
    : new JsonRepository(config.JSON_DB_PATH);
const server = app(db).listen(config.PORT, "0.0.0.0", () =>
  console.info(JSON.stringify({ event: "listening", port: config.PORT })),
);
let stopping = false;
function shutdown() {
  if (stopping) return;
  stopping = true;
  setTimeout(() => process.exit(1), 12000).unref();
  const drain = setTimeout(() => server.closeAllConnections(), 8000);
  server.close(async () => {
    clearTimeout(drain);
    await db.close();
    console.info(JSON.stringify({ event: "stopped" }));
  });
}
process.on("SIGINT", shutdown).on("SIGTERM", shutdown);
