import assert from "node:assert/strict";
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { after, before, test } from "node:test";
import { handle } from "../../src/app.ts";

let server: Server;
let base: string;

before(async () => {
  server = createServer(handle);
  await new Promise<void>((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${String((server.address() as AddressInfo).port)}`;
});

after(() => {
  server.close();
});

test("GET /healthz answers 200", async () => {
  const res = await fetch(`${base}/healthz`);
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { status: "ok" });
});

test("GET / answers 200", async () => {
  assert.equal((await fetch(`${base}/`)).status, 200);
});

test("an unknown path answers 404", async () => {
  assert.equal((await fetch(`${base}/nope`)).status, 404);
});
