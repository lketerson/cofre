import { defineConfig } from "wxt";

// Os arquivos .env.<modo>.local ficam na raiz do monorepo, compartilhados com o website e o app.
export default defineConfig({
  manifest: {
    name: "Cofre",
    description: "Preenche senhas guardadas no seu celular.",
    // Sem <all_urls> nem host_permissions: o acesso à aba vem do clique do usuário (activeTab) e cai ao navegar.
    permissions: ["activeTab", "scripting"],
  },
  vite: () => ({ envDir: "../.." }),
});
