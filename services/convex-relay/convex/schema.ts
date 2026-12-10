import { defineSchema, defineTable } from "convex/server";
import { v } from "convex/values";

// Campos e estados são contrato wire da proposta v1 (docs/spec/docs/architecture/RELAY.md).
// O relay só guarda hash dos tokens e um envelope opaco (HPKE): nada em claro.
export default defineSchema({
  loginSessions: defineTable({
    sessionId: v.string(),
    readerTokenHash: v.string(),
    writerTokenHash: v.string(),
    status: v.union(
      v.literal("pending"),
      v.literal("authorized"),
      v.literal("consumed"),
      v.literal("cancelled"),
      v.literal("expired"),
    ),
    encryptedEnvelope: v.optional(v.object({ encapsulatedKey: v.string(), ciphertext: v.string() })),
    createdAtMs: v.number(),
    expiresAtMs: v.number(),
  })
    .index("por_sessao", ["sessionId"])
    .index("por_expiracao", ["expiresAtMs"]),
});
