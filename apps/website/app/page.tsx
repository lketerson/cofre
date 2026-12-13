import { Orb } from "@cofre/design-system/components/Orb";
import Image from "next/image";
import { NOME_PROVISORIO } from "@/lib/marca";
import { lerStatusRelay } from "@/lib/status.service";

export const dynamic = "force-dynamic";

export default async function Inicio() {
  const status = await lerStatusRelay();
  return (
    <main className="landing">
      <div className="barra">
        <a className="marca" href="#inicio" aria-label={`${NOME_PROVISORIO}, início`}>
          <Orb size="sm" idle />
          <span>{NOME_PROVISORIO}</span>
        </a>
        <nav aria-label="Navegação principal">
          <a href="#como-funciona">Como funciona</a>
          <a href="#privacidade">Privacidade</a>
          <a href="#status">Status</a>
        </nav>
        <a className="botao botao-pequeno" href="#desenvolvimento">
          Em desenvolvimento
        </a>
      </div>

      <section className="hero" id="inicio" aria-labelledby="titulo-principal">
        <div className="hero-texto">
          <p className="sobretitulo">
            <span className="ponto" /> Identidades, no seu celular
          </p>
          <h1 id="titulo-principal">Entre nos seus projetos. Sem recomeçar do zero.</h1>
          <p className="hero-resumo">
            Um cofre local para suas credenciais. Quando chega a hora de entrar, o celular confirma e o navegador
            preenche.
          </p>
          <div className="hero-acoes">
            <a className="botao" href="#como-funciona">
              Conheça o fluxo
            </a>
            <a className="link-sutil" href="#privacidade">
              Onde ficam suas credenciais?
            </a>
          </div>
          <p className="hero-nota">Em desenvolvimento · sem formulário de espera</p>
        </div>
        <div className="hero-visual" aria-label="Orbe de pontos em uma composição escura" role="img">
          <Image className="hero-imagem" src="/landing/imagem.hero.webp" alt="" width={1536} height={1024} priority />
          <span className="visual-legenda">
            A fonte da verdade
            <br />
            fica com você.
          </span>
          <span className="visual-coordenada">LOCAL · CELULAR</span>
        </div>
      </section>

      <div className="faixa-verdade" aria-label="Resumo do produto">
        <span>Armazenamento local cifrado</span>
        <span aria-hidden="true">·</span>
        <span>Confirmação no celular</span>
        <span aria-hidden="true">·</span>
        <span>Relay sem senha em claro</span>
      </div>

      <section className="secao fluxo" id="como-funciona" aria-labelledby="titulo-fluxo">
        <div className="secao-cabecalho">
          <p className="sobretitulo">Um fluxo, dois dispositivos</p>
          <h2 id="titulo-fluxo">O acesso começa no celular.</h2>
          <p>O celular guarda. Você confere. A extensão preenche o login autorizado.</p>
        </div>
        <ol className="etapas">
          <li>
            <span className="etapa-marcador">
              <Orb size="sm" idle />
            </span>
            <div>
              <h3>Guarde no celular</h3>
              <p>As credenciais ficam no banco local cifrado do aparelho.</p>
            </div>
            <span className="etapa-local">01 / COFRE</span>
          </li>
          <li>
            <span className="etapa-marcador">
              <Orb size="sm" idle />
            </span>
            <div>
              <h3>Confirme o pedido</h3>
              <p>Confira a origem e aprove o login no celular com biometria.</p>
            </div>
            <span className="etapa-local">02 / CELULAR</span>
          </li>
          <li>
            <span className="etapa-marcador">
              <Orb size="sm" idle />
            </span>
            <div>
              <h3>Entre no navegador</h3>
              <p>A extensão recebe o envelope cifrado e preenche os campos autorizados.</p>
            </div>
            <span className="etapa-local">03 / EXTENSÃO</span>
          </li>
        </ol>
      </section>

      <section className="privacidade" id="privacidade" aria-labelledby="titulo-privacidade">
        <div className="privacidade-orbe">
          <Orb px={176} dots={320} variant="gyro" />
        </div>
        <div className="privacidade-texto">
          <p className="sobretitulo">O limite importa</p>
          <h2 id="titulo-privacidade">O relay transporta. Não recebe sua senha em claro.</h2>
          <p>
            O celular cifra a resposta para a extensão. O relay encaminha o envelope, mas ainda pode ver metadados e
            afetar a disponibilidade do serviço.
          </p>
          <p className="privacidade-nota">
            A proteção também depende dos dispositivos e sites envolvidos. Não há promessa de segurança absoluta.
          </p>
        </div>
      </section>

      <section className="proximos-passos" aria-labelledby="titulo-proximos">
        <div>
          <p className="sobretitulo">Mais adiante</p>
          <h2 id="titulo-proximos">Códigos de autenticação, no celular.</h2>
        </div>
        <p>Um autenticador TOTP está previsto para uma próxima etapa. Ainda não está disponível.</p>
        <span className="etapa-local">PREVISTO</span>
      </section>

      <section className="status-relay" id="status" aria-labelledby="titulo-status">
        <div>
          <p className="sobretitulo">Transparência operacional</p>
          <h2 id="titulo-status">Status do relay</h2>
        </div>
        {status ? (
          <dl className="status-dados">
            <div>
              <dt>Ambiente</dt>
              <dd data-testid="ambiente">{status.ambiente}</dd>
            </div>
            <div>
              <dt>Protocolo</dt>
              <dd>v{status.versaoProtocolo}</dd>
            </div>
            <div>
              <dt>Conexão</dt>
              <dd>
                <span className="status-ponto" /> Respondendo
              </dd>
            </div>
          </dl>
        ) : (
          <p className="status-indisponivel">
            <span className="status-ponto status-erro" /> Relay indisponível no momento.
          </p>
        )}
      </section>

      <footer id="desenvolvimento">
        <a className="marca" href="#inicio">
          <Orb size="sm" idle />
          <span>{NOME_PROVISORIO}</span>
        </a>
        <p>Em desenvolvimento · sem formulário de espera.</p>
        <a className="voltar-topo" href="#inicio">
          Voltar ao início
        </a>
      </footer>
    </main>
  );
}
