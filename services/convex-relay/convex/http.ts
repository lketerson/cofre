import { httpRouter } from "convex/server";
import { httpAction } from "./_generated/server";
import { lerStatus } from "./status";

// O app mobile fala com o relay por HTTP actions (docs/spec/docs/architecture/RELAY.md).
const http = httpRouter();
http.route({
  path: "/status",
  method: "GET",
  handler: httpAction(async () => Response.json(lerStatus(), { headers: { "Cache-Control": "no-store" } })),
});
export default http;
