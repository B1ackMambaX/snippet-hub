import { MetadataCredentialsProvider } from "@ydbjs/auth/metadata";
import { Driver } from "@ydbjs/core";
import { query, type SQL } from "@ydbjs/query";
import { QueryClient } from "@ydbjs/query/client";
import { Timestamp } from "@ydbjs/value/primitive";
import type { Repository } from "./repository.js";
import { Unavailable } from "./repository.js";
import type { Snippet, Changes } from "./model.js";
import { record } from "./schemas.js";

type Row = Omit<Snippet, "createdAt" | "updatedAt"> & {
  created_at: Date;
  updated_at: Date;
};
const timestamp = (iso: string) => new Timestamp(new Date(iso));
function decode({ created_at, updated_at, ...fields }: Row) {
  return record.parse({
    ...fields,
    createdAt: created_at.toISOString(),
    updatedAt: updated_at.toISOString(),
  });
}
async function find(sql: SQL, id: string) {
  const [rows] = await sql<[Row]>`SELECT * FROM snippets WHERE id=${id}`;
  return rows[0] && decode(rows[0]);
}
export class YdbRepository implements Repository {
  static cloud(endpoint: string, path: string) {
    return new YdbRepository(
      new Driver(`grpcs://${endpoint}${path}`, {
        credentialsProvider: new MetadataCredentialsProvider(),
      }),
    );
  }
  private client: QueryClient;
  private sql: ReturnType<typeof query>;
  constructor(private driver: Driver) {
    this.client = new QueryClient(this.driver);
    this.sql = query(this.client);
  }
  private async run<T>(fn: (signal: AbortSignal) => Promise<T>, ms = 6500) {
    const signal = AbortSignal.timeout(ms);
    try {
      await this.driver.ready(signal);
      return await fn(signal);
    } catch (e) {
      console.error(
        JSON.stringify({
          timestamp: new Date().toISOString(),
          level: "error",
          event: "ydb_failure",
          reason: e instanceof Error ? e.name : "unknown",
        }),
      );
      throw new Unavailable();
    }
  }
  list() {
    return this.run(async (signal) => {
      const [rows] = await this.sql<[Row]>`SELECT * FROM snippets`.signal(
        signal,
      );
      return rows.map(decode);
    });
  }
  get(id: string) {
    return this.run((signal) =>
      this.sql.begin({ signal }, (tx) => find(tx, id)),
    );
  }
  create(s: Snippet) {
    return this.run(async (signal) => {
      await this
        .sql`INSERT INTO snippets (id,title,description,language,code,created_at,updated_at) VALUES (${s.id},${s.title},${s.description},${s.language},${s.code},${timestamp(s.createdAt)},${timestamp(s.updatedAt)})`.signal(
        signal,
      );
    });
  }
  update(id: string, patch: Changes) {
    return this.run((signal) =>
      this.sql.begin({ signal }, async (tx) => {
        const row = await find(tx, id);
        if (!row) return undefined;
        const s = { ...row, ...patch };
        await tx`UPDATE snippets SET title=${s.title},description=${s.description},language=${s.language},code=${s.code},updated_at=${timestamp(s.updatedAt)} WHERE id=${id}`;
        return s;
      }),
    );
  }
  delete(id: string) {
    return this.run((signal) =>
      this.sql.begin({ signal }, async (tx) => {
        if (!(await find(tx, id))) return false;
        await tx`DELETE FROM snippets WHERE id=${id}`;
        return true;
      }),
    );
  }
  health() {
    return this.run(async (signal) => {
      await this.sql`SELECT id FROM snippets LIMIT 1`.signal(signal);
    }, 1200);
  }
  async close() {
    try {
      await this.client.close();
    } finally {
      this.driver.close();
    }
  }
}
