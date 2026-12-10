import "@cofre/design-system/tokens.css";
import "./popup.css";
import { ConvexHttpClient } from "convex/browser";
import { makeFunctionReference } from "convex/server";

interface StatusRelay {
  ambiente: string;
  versaoProtocolo: number;
}

const obterStatus = makeFunctionReference<"query", Record<string, never>, StatusRelay>("status:obter");
const alvo = document.querySelector<HTMLElement>("#ambiente")!;
const url = import.meta.env.WXT_CONVEX_URL as string | undefined;

if (!url) {
  alvo.textContent = "WXT_CONVEX_URL não definida";
} else {
  new ConvexHttpClient(url)
    .query(obterStatus, {})
    .then((status) => (alvo.textContent = `${status.ambiente} (protocolo ${status.versaoProtocolo})`))
    .catch(() => (alvo.textContent = "indisponível"));
}
