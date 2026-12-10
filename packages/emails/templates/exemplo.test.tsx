import { render } from "@react-email/components";
import { expect, test } from "vitest";
import EmailExemplo from "./exemplo";

test("exemplo renderiza nome, link e aviso de segurança", async () => {
  const html = await render(<EmailExemplo nome="Maria" url="https://cofre.lketerson.com" />);
  expect(html).toContain("Olá, <!-- -->Maria");
  expect(html).toContain('href="https://cofre.lketerson.com"');
  expect(html).toContain("nunca pede sua senha");
});
