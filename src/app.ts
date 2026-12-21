import type { IncomingMessage, ServerResponse } from "node:http";

/** Answers every request; the pipelines' smoke tests call the first two routes. */
export function handle(req: IncomingMessage, res: ServerResponse): void {
  const path = new URL(req.url ?? "/", "http://localhost").pathname;
  if (req.method === "GET" && path === "/healthz") {
    reply(res, 200, { status: "ok" });
  } else if (req.method === "GET" && path === "/") {
    reply(res, 200, { service: "node-service", message: "Hello from the pipeline." });
  } else {
    reply(res, 404, { error: "not found" });
  }
}

function reply(res: ServerResponse, status: number, body: object): void {
  res.writeHead(status, { "content-type": "application/json" });
  res.end(JSON.stringify(body));
}
