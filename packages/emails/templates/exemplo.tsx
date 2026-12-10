import { Button, Heading, Text } from "@react-email/components";
import { EmailBase } from "./_base";
import { cor, espaco, raio } from "./_tokens";

export interface EmailExemploProps {
  nome: string;
  url: string;
}

/** Template de exemplo: mostra título, texto e botão sobre a base. */
export default function EmailExemplo({ nome, url }: EmailExemploProps) {
  return (
    <EmailBase previa={`Olá, ${nome}. Este é um e-mail de exemplo do Cofre.`}>
      <Heading as="h1" style={{ margin: `0 0 ${espaco[3]}`, fontSize: "20px", lineHeight: "28px", fontWeight: 500 }}>
        Olá, {nome}
      </Heading>
      <Text style={{ margin: `0 0 ${espaco[6]}`, fontSize: "15px", lineHeight: "22px", color: cor.texto2 }}>
        Este é um e-mail de exemplo, para conferir a identidade visual dos e-mails do Cofre.
      </Text>
      <Button
        href={url}
        style={{
          background: cor.destaque,
          color: cor.sobreDestaque,
          borderRadius: raio.pill,
          padding: `${espaco[3]} ${espaco[6]}`,
          fontSize: "14px",
          fontWeight: 500,
        }}
      >
        Abrir o Cofre
      </Button>
    </EmailBase>
  );
}

EmailExemplo.PreviewProps = { nome: "Maria", url: "https://cofre.lketerson.com" } satisfies EmailExemploProps;
