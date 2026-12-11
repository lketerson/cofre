import { defineConfig } from "@playwright/test";

// e2e fora do `pnpm test`: precisa de Chromium instalado (`pnpm exec playwright install chromium`).
export default defineConfig({ testDir: "e2e", testMatch: "*.e2e.ts", use: { headless: true } });
