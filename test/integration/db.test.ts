import assert from "node:assert/strict";
import { test } from "node:test";
import pg from "pg";

// Runs after `npm run db:migrate`, against the same DATABASE_URL.
test("the migrations created the greetings table", async () => {
  const client = new pg.Client({ connectionString: process.env.DATABASE_URL });
  await client.connect();
  try {
    await client.query("INSERT INTO greetings (message) VALUES ($1)", ["hello"]);
    const { rows } = await client.query<{ count: string }>("SELECT count(*) FROM greetings");
    assert.ok(Number(rows[0]?.count) >= 1);
  } finally {
    await client.end();
  }
});
