import { convexTest } from "convex-test";
import { describe, expect, test } from "vitest";
import { api } from "./_generated/api";
import schema from "./schema";

const modules = import.meta.glob("./**/*.ts");

describe("status", () => {
  test("query devolve o ambiente configurado", async () => {
    process.env.AMBIENTE = "teste";
    const t = convexTest(schema, modules);
    expect(await t.query(api.status.obter, {})).toEqual({ ambiente: "teste", versaoProtocolo: 1 });
  });

  test("http /status responde JSON", async () => {
    process.env.AMBIENTE = "teste";
    const t = convexTest(schema, modules);
    const res = await t.fetch("/status", { method: "GET" });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ ambiente: "teste", versaoProtocolo: 1 });
  });
});
