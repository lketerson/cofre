import { defineConfig } from "wxt";

// Os arquivos .env.<modo>.local ficam na raiz do monorepo, compartilhados com o website e o app.
export default defineConfig({
  manifest: {
    name: "Cofre",
    description: "Preenche senhas guardadas no seu celular.",
  },
  vite: () => ({ envDir: "../.." }),
});
