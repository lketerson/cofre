// Preview do design system do Cofre. Sem dependências; orb.js vem antes.
(function () {
  "use strict";
  var raiz = document.documentElement;
  var reduzido = matchMedia("(prefers-reduced-motion: reduce)").matches;

  /* ---------- tema ---------- */
  var botaoTema = document.getElementById("tema");
  function aplicarRotuloTema() {
    var claro = raiz.dataset.theme === "light";
    botaoTema.textContent = claro ? "Tema escuro" : "Tema claro";
    botaoTema.setAttribute("aria-pressed", String(claro));
  }
  botaoTema.addEventListener("click", function () {
    var claro = raiz.dataset.theme !== "light";
    if (claro) raiz.dataset.theme = "light";
    else delete raiz.dataset.theme;
    try {
      localStorage.setItem("cofre-tema", claro ? "light" : "dark");
    } catch (e) {}
    aplicarRotuloTema();
    preencherAmostras();
    carregarFotos();
  });
  aplicarRotuloTema();

  /* ---------- escala da prancheta (reduzida / tamanho real) ---------- */
  var botaoEscala = document.getElementById("btn-escala");
  botaoEscala.addEventListener("click", function () {
    var real = document.getElementById("prancheta").classList.toggle("real");
    botaoEscala.setAttribute("aria-pressed", String(real));
    botaoEscala.textContent = real ? "Reduzir" : "Tamanho real";
  });

  /* ---------- modo do leitor (vinculado / avulso) ---------- */
  document.querySelectorAll(".leitor").forEach(function (tela) {
    tela.querySelectorAll(".seg button").forEach(function (b) {
      b.addEventListener("click", function () {
        tela.dataset.modo = b.dataset.modo;
        tela.querySelectorAll(".seg button").forEach(function (o) {
          o.setAttribute("aria-pressed", String(o === b));
        });
      });
    });
  });

  /* ---------- ação do popup (entrar / adicionar): só marca o botão ---------- */
  document.querySelectorAll(".pp-seg").forEach(function (seg) {
    seg.querySelectorAll("button").forEach(function (b) {
      b.addEventListener("click", function () {
        seg.querySelectorAll("button").forEach(function (o) {
          o.setAttribute("aria-pressed", String(o === b));
        });
      });
    });
  });

  /* ---------- QR ilustrativo ----------
     Grade 25x25 com padrões de posição e zona de silêncio de 4 módulos.
     Os módulos de dados são aleatórios (semente fixa) e não há informação de
     formato válida: o desenho NÃO é decodificável por leitor nenhum. */
  function prng(semente) {
    var a = semente >>> 0;
    return function () {
      a = (a + 0x6d2b79f5) >>> 0;
      var t = a;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  function desenharQr(semente) {
    var N = 25,
      Q = 4,
      aleatorio = prng(semente),
      mods = [];
    function emLocalizador(x, y) {
      return (x < 8 && y < 8) || (x > N - 9 && y < 8) || (x < 8 && y > N - 9);
    }
    function localizador(x, y) {
      var ox = x > N - 9 ? N - 7 : 0,
        oy = y > N - 9 ? N - 7 : 0;
      var dx = x - ox,
        dy = y - oy;
      if (dx < 0 || dy < 0 || dx > 6 || dy > 6) return false; // separador
      if (dx === 0 || dy === 0 || dx === 6 || dy === 6) return true;
      return dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4;
    }
    for (var y = 0; y < N; y++) {
      for (var x = 0; x < N; x++) {
        var escuro;
        if (emLocalizador(x, y)) escuro = localizador(x, y);
        else if (y === 6 || x === 6) escuro = (x + y) % 2 === 0;
        else escuro = aleatorio() < 0.48;
        if (escuro) mods.push("M" + (x + Q) + " " + (y + Q) + "h1v1h-1z");
      }
    }
    var L = N + Q * 2;
    return (
      '<svg class="qr" viewBox="0 0 ' +
      L +
      " " +
      L +
      '" role="img" aria-label="QR-Code ilustrativo, não decodificável" shape-rendering="crispEdges">' +
      '<rect class="placa" width="' +
      L +
      '" height="' +
      L +
      '" rx="1.2"/>' +
      '<path class="mods" d="' +
      mods.join("") +
      '"/></svg>'
    );
  }
  document.querySelectorAll("[data-qr]").forEach(function (el) {
    el.innerHTML = desenharQr(Number(el.dataset.qr) || 1);
    if (el.closest(".nb-popup")) el.querySelector("svg").setAttribute("aria-hidden", "true");
  });

  /* ---------- QR da extensão: semente nova a cada 5 s ----------
     A sessão (contagem de 2:00) segue; só o desenho troca. O código de
     confirmação do avulso não muda depois de lido. */
  document.querySelectorAll("[data-rotaciona]").forEach(function (bloco) {
    var alvo = bloco.querySelector("[data-qr]"),
      semente = Number(alvo.dataset.qr) || 1;
    var ciclo = bloco.querySelector(".ciclo i");
    setInterval(function () {
      semente += 1;
      alvo.innerHTML = desenharQr(semente);
      if (ciclo) {
        ciclo.style.animation = "none";
        void ciclo.offsetWidth;
        ciclo.style.animation = "";
      }
    }, 5000);
  });

  /* ---------- contagem do QR vinculado (demonstração, recomeça) ---------- */
  function formatar(s) {
    return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
  }
  document.querySelectorAll("[data-contagem]").forEach(function (box) {
    var total = Number(box.dataset.contagem),
      resta = Number(box.dataset.resta || total);
    var tempo = box.querySelector(".tempo"),
      barra = box.querySelector(".trilho i");
    var limite = Number(box.dataset.acabando || 20);
    // autenticador: a cada ciclo entra o próximo código fictício da lista
    var codigos = box.dataset.codigos ? box.dataset.codigos.split("|") : null,
      vez = 0;
    var alvo = codigos && box.closest(".codigo-totp, .linha-totp").querySelector(".codigo");
    var anel = box.classList.contains("anel");
    function pintar() {
      tempo.textContent = anel ? resta : box.dataset.codigos ? resta + " s" : formatar(resta);
      if (barra) barra.style.transform = "scaleX(" + resta / total + ")";
      box.style.setProperty("--p", resta / total);
      box.classList.toggle("acabando", resta <= limite);
    }
    pintar();
    setInterval(function () {
      resta = resta > 0 ? resta - 1 : total;
      if (codigos && resta === total) alvo.textContent = codigos[++vez % codigos.length];
      pintar();
    }, 1000);
  });
  document.querySelectorAll("[data-expira]").forEach(function (el) {
    var resta = Number(el.dataset.expira),
      inicial = resta;
    setInterval(function () {
      resta = resta > 0 ? resta - 1 : inicial;
      el.textContent = formatar(resta);
    }, 1000);
  });

  /* ---------- fundamentos lidos dos tokens ---------- */
  var cores = [
    "bg",
    "surface",
    "surface-2",
    "border",
    "border-strong",
    "text",
    "text-2",
    "text-3",
    "accent",
    "on-accent",
    "focus",
    "good",
    "warn",
    "crit",
    "info",
  ];
  function token(nome) {
    return getComputedStyle(raiz)
      .getPropertyValue("--" + nome)
      .trim();
  }
  function preencherAmostras() {
    var alvo = document.getElementById("amostras");
    alvo.innerHTML = cores
      .filter(token)
      .map(function (n) {
        return (
          '<div class="amostra"><span class="cor" style="background:var(--' +
          n +
          ')"></span>' +
          '<span class="nm">--' +
          n +
          '</span><span class="hx">' +
          token(n) +
          "</span></div>"
        );
      })
      .join("");
  }
  preencherAmostras();

  document.getElementById("escala").innerHTML = [1, 2, 3, 4, 6, 8, 12]
    .filter(function (n) {
      return token("space-" + n);
    })
    .map(function (n) {
      return (
        "<div><span>--space-" +
        n +
        " · " +
        token("space-" + n) +
        '</span><i style="width:var(--space-' +
        n +
        ')"></i></div>'
      );
    })
    .join("");

  document.getElementById("raios").innerHTML = ["xs", "sm", "md", "lg", "xl", "pill"]
    .filter(function (n) {
      return token("radius-" + n);
    })
    .map(function (n) {
      var valor = token("radius-" + n);
      return (
        '<div><i style="border-radius:var(--radius-' +
        n +
        ')"></i><span>' +
        n +
        " · " +
        (n === "pill" ? "total" : valor) +
        "</span></div>"
      );
    })
    .join("");

  /* ---------- segredo oculto por padrão ---------- */
  document.querySelectorAll("[data-revelar]").forEach(function (b) {
    var alvo = b.closest(".item").querySelector("[data-segredo]");
    var mascara = alvo.textContent;
    var uso = b.querySelector("use");
    b.addEventListener("click", function () {
      var ver = b.getAttribute("aria-pressed") !== "true";
      b.setAttribute("aria-pressed", String(ver));
      b.setAttribute("aria-label", (ver ? "Esconder" : "Mostrar") + " senha de exemplo.com");
      alvo.textContent = ver ? alvo.dataset.segredo : mascara;
      uso.setAttribute("href", "#" + (ver ? "eye-slash" : "eye"));
    });
  });

  /* ---------- botão carregando com orbe ---------- */
  var btnCarregar = document.getElementById("btn-carregar");
  btnCarregar.addEventListener("click", function () {
    if (btnCarregar.disabled) return;
    btnCarregar.disabled = true;
    btnCarregar.innerHTML = '<span class="orb" data-variant="working" data-size="sm"></span>Entrando';
    Orbe.montar(btnCarregar.querySelector(".orb"));
    setTimeout(function () {
      btnCarregar.disabled = false;
      btnCarregar.innerHTML = "<span>Entrar</span>";
      btnCarregar.focus();
    }, 2400);
  });

  /* ---------- folha inferior (Esc fecha nativamente) ---------- */
  var folha = document.getElementById("folha");
  var abrirFolha = document.getElementById("abrir-folha");
  abrirFolha.addEventListener("click", function () {
    folha.showModal();
  });
  folha.querySelector("[data-fechar]").addEventListener("click", function () {
    folha.close();
  });
  folha.addEventListener("click", function (e) {
    if (e.target === folha) folha.close();
  });
  folha.addEventListener("close", function () {
    abrirFolha.focus();
  });

  /* ---------- toast ---------- */
  var toast = document.getElementById("toast"),
    timerToast;
  document.getElementById("abrir-toast").addEventListener("click", function () {
    toast.classList.remove("ver");
    void toast.offsetWidth;
    toast.classList.add("ver");
    clearTimeout(timerToast);
    timerToast = setTimeout(function () {
      toast.classList.remove("ver");
    }, 4000);
  });

  /* ---------- imagens opcionais em img/ ----------
     Cada [data-foto] tenta img/<nome>.webp (ou <nome>-claro.webp no tema claro,
     quando tem data-foto-claro). Se o arquivo não existe, fica o fallback. */
  function carregarFotos() {
    var claro = raiz.dataset.theme === "light";
    document.querySelectorAll("[data-foto]").forEach(function (el) {
      if (claro && el.hasAttribute("data-foto-so-escuro")) {
        el.hidden = true;
        el.parentElement.classList.remove("com-foto");
        return;
      }
      var nome = el.dataset.foto + (claro && el.hasAttribute("data-foto-claro") ? "-claro" : "");
      var src = "img/" + nome + ".webp";
      var img = new Image();
      img.onload = function () {
        if (el.classList.contains("camera")) {
          el.style.setProperty("--foto", 'url("' + src + '")');
          el.classList.add("com-foto");
          return;
        }
        (el.tagName === "IMG" ? el : el.querySelector("img")).src = src;
        el.hidden = false;
        el.parentElement.classList.add("com-foto");
      };
      img.onerror = function () {
        el.classList.remove("com-foto");
        if (!el.classList.contains("camera")) {
          el.hidden = true;
          el.parentElement.classList.remove("com-foto");
        }
      };
      img.src = src;
    });
  }
  carregarFotos();

  if (window.Orbe) Orbe.montarTodos();
  if (reduzido)
    document.querySelectorAll(".contagem .trilho i").forEach(function (i) {
      i.style.transition = "none";
    });
})();
