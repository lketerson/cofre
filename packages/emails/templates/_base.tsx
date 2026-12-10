import { Body, Container, Head, Html, Preview, Section, Text } from "@react-email/components";
import type { ReactNode } from "react";
import { cor, espaco, fonte, raio } from "./_tokens";

export interface EmailBaseProps {
  previa: string;
  children: ReactNode;
}

/** Moldura comum de todos os e-mails do Cofre. */
export function EmailBase({ previa, children }: EmailBaseProps) {
  return (
    <Html lang="pt-BR">
      <Head />
      <Preview>{previa}</Preview>
      <Body
        style={{
          margin: 0,
          padding: `${espaco[8]} ${espaco[4]}`,
          background: cor.fundo,
          fontFamily: fonte.sans,
          color: cor.texto,
        }}
      >
        <Container style={{ maxWidth: "560px" }}>
          <Text
            style={{
              margin: `0 0 ${espaco[4]}`,
              fontFamily: fonte.mono,
              fontSize: "11px",
              letterSpacing: ".08em",
              textTransform: "uppercase",
              color: cor.texto3,
            }}
          >
            Cofre
          </Text>
          <Section
            style={{
              background: cor.superficie,
              border: `1px solid ${cor.borda}`,
              borderRadius: raio.lg,
              padding: espaco[6],
            }}
          >
            {children}
          </Section>
          <Text style={{ margin: `${espaco[4]} 0 0`, fontSize: "12px", lineHeight: "16px", color: cor.texto3 }}>
            Você recebeu este e-mail porque usa o Cofre. O Cofre nunca pede sua senha por e-mail.
          </Text>
        </Container>
      </Body>
    </Html>
  );
}
