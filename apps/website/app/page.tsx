import { Card } from "@cofre/design-system/components/Card";
import { lerStatusRelay } from "@/lib/status.service";

export const dynamic = "force-dynamic";

export default async function Inicio() {
  const status = await lerStatusRelay();
  return (
    <main className="mx-auto flex min-h-dvh max-w-[var(--content-max)] flex-col justify-center gap-[var(--section-gap)] px-[var(--gutter)] py-[var(--area-gap)]">
      <header className="flex flex-col gap-[var(--title-gap)]">
        <p className="eb">Cofre</p>
        <h1 className="m-0 text-[32px] leading-10 font-medium tracking-[-0.02em]">Suas senhas ficam no seu celular.</h1>
        <p className="prose m-0 text-text-2">
          Em construção. O Cofre guarda credenciais só no aparelho e entrega o login ao navegador por QR, com sua
          confirmação.
        </p>
      </header>
      <Card title="Relay" subtitle="Leitura do Convex" className="max-w-[480px]">
        {status ? (
          <dl className="m-0 grid grid-cols-[auto_1fr] gap-x-4 gap-y-2 text-sm">
            <dt className="text-text-3">Ambiente</dt>
            <dd className="mono m-0" data-testid="ambiente">
              {status.ambiente}
            </dd>
            <dt className="text-text-3">Protocolo</dt>
            <dd className="mono m-0">v{status.versaoProtocolo}</dd>
          </dl>
        ) : (
          <p className="m-0 text-sm text-crit">Relay indisponível no momento.</p>
        )}
      </Card>
    </main>
  );
}
