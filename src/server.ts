import { createServer } from "node:http";
import { handle } from "./app.ts";

// Cloud Run and Kubernetes set PORT; 8080 is the Dockerfile's EXPOSE.
const port = Number(process.env.PORT ?? 8080);
const server = createServer(handle);

server.listen(port, () => {
  console.log(JSON.stringify({ message: "listening", port }));
});

// The platform sends SIGTERM before it stops a container: finish open requests.
process.on("SIGTERM", () => {
  server.close(() => process.exit(0));
});
