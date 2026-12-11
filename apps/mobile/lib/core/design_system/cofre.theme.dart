import 'package:material_ui/material_ui.dart';

/// Cores do Cofre: espelho dos tokens de packages/design-system/tokens.css.
/// As telas leem por `context.cores`; nunca instanciam `Color` nem usam `Colors`.
@immutable
class CoresCofre extends ThemeExtension<CoresCofre> {
  const CoresCofre({
    required this.fundo,
    required this.superficie,
    required this.superficie2,
    required this.borda,
    required this.bordaForte,
    required this.texto,
    required this.texto2,
    required this.texto3,
    required this.destaque,
    required this.sobreDestaque,
    required this.foco,
    required this.sucesso,
    required this.alerta,
    required this.critico,
    required this.info,
    required this.fundoQr,
    required this.frenteQr,
  });

  final Color fundo;
  final Color superficie;
  final Color superficie2;
  final Color borda;
  final Color bordaForte;
  final Color texto;
  final Color texto2;
  final Color texto3;
  final Color destaque;
  final Color sobreDestaque;
  final Color foco;
  final Color sucesso;
  final Color alerta;
  final Color critico;
  final Color info;

  /// QR sempre escuro sobre claro nos dois temas: leitores falham com QR invertido.
  final Color fundoQr;
  final Color frenteQr;

  static const claro = CoresCofre(
    fundo: Color(0xFFF3F4F6),
    superficie: Color(0xFFFFFFFF),
    superficie2: Color(0xFFF7F8FA),
    borda: Color(0xFFE7E8EB),
    bordaForte: Color(0xFF80858D),
    texto: Color(0xFF111214),
    texto2: Color(0xFF5F636B),
    texto3: Color(0xFF656A73),
    destaque: Color(0xFF111214),
    sobreDestaque: Color(0xFFFFFFFF),
    foco: Color(0xFF3B5BDB),
    sucesso: Color(0xFF0F7A51),
    alerta: Color(0xFF9A5B00),
    critico: Color(0xFFC92A2A),
    info: Color(0xFF3B5BDB),
    fundoQr: Color(0xFFFFFFFF),
    frenteQr: Color(0xFF000000),
  );

  static const escuro = CoresCofre(
    fundo: Color(0xFF050506),
    superficie: Color(0xFF0D0D0F),
    superficie2: Color(0xFF151518),
    borda: Color(0xFF1F1F23),
    bordaForte: Color(0xFF64676E),
    texto: Color(0xFFEDEDEE),
    texto2: Color(0xFF9B9CA3),
    texto3: Color(0xFF7D7F86),
    destaque: Color(0xFFEDEDEE),
    sobreDestaque: Color(0xFF050506),
    foco: Color(0xFF8EA6FF),
    sucesso: Color(0xFF3DBE84),
    alerta: Color(0xFFE0A23A),
    critico: Color(0xFFF26B6B),
    info: Color(0xFF8EA6FF),
    fundoQr: Color(0xFFFFFFFF),
    frenteQr: Color(0xFF000000),
  );

  @override
  CoresCofre copyWith() => this;

  @override
  CoresCofre lerp(CoresCofre? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return CoresCofre(
      fundo: c(fundo, other.fundo),
      superficie: c(superficie, other.superficie),
      superficie2: c(superficie2, other.superficie2),
      borda: c(borda, other.borda),
      bordaForte: c(bordaForte, other.bordaForte),
      texto: c(texto, other.texto),
      texto2: c(texto2, other.texto2),
      texto3: c(texto3, other.texto3),
      destaque: c(destaque, other.destaque),
      sobreDestaque: c(sobreDestaque, other.sobreDestaque),
      foco: c(foco, other.foco),
      sucesso: c(sucesso, other.sucesso),
      alerta: c(alerta, other.alerta),
      critico: c(critico, other.critico),
      info: c(info, other.info),
      fundoQr: c(fundoQr, other.fundoQr),
      frenteQr: c(frenteQr, other.frenteQr),
    );
  }
}

/// Espaços e raios do Cofre (escala de 4 de tokens.css). Iguais nos dois temas.
@immutable
class MedidasCofre extends ThemeExtension<MedidasCofre> {
  const MedidasCofre();

  /// --inner-gap: dentro de um mesmo item.
  double get interno => 4;

  /// --title-gap: título → conteúdo.
  double get titulo => 8;

  /// --list-gap: entre itens de lista e campos.
  double get lista => 12;

  /// --gutter / --card-pad: lateral da tela e padding de card.
  double get margem => 16;

  /// --section-gap: entre seções.
  double get secao => 24;

  /// --area-gap: entre grandes áreas.
  double get area => 32;

  double get raioPequeno => 8;
  double get raioMedio => 12;
  double get raioGrande => 18;

  @override
  MedidasCofre copyWith() => this;

  @override
  MedidasCofre lerp(MedidasCofre? other, double t) => this;
}

abstract final class TemaCofre {
  static ThemeData claro() => _tema(Brightness.light, CoresCofre.claro);
  static ThemeData escuro() => _tema(Brightness.dark, CoresCofre.escuro);

  static ThemeData _tema(Brightness brilho, CoresCofre cores) {
    const medidas = MedidasCofre();
    final textos = _textos(ThemeData(brightness: brilho).textTheme, cores);
    final raioMedio = BorderRadius.circular(medidas.raioMedio);
    final raioPequeno = BorderRadius.circular(medidas.raioPequeno);
    const alturaBotao = Size(64, 48); // .btn: 48 px; largura mínima, não infinita
    final formaBotao = RoundedRectangleBorder(borderRadius: raioMedio);
    const paddingBotao = EdgeInsets.symmetric(horizontal: 20);
    final rotuloBotao = textos.labelLarge;
    OutlineInputBorder bordaCampo(Color cor, [double largura = 1]) => OutlineInputBorder(
      borderRadius: raioPequeno,
      borderSide: BorderSide(color: cor, width: largura),
    );

    return ThemeData(
      brightness: brilho,
      fontFamily: _sans,
      colorScheme: ColorScheme(
        brightness: brilho,
        primary: cores.destaque,
        onPrimary: cores.sobreDestaque,
        secondary: cores.texto2,
        onSecondary: cores.fundo,
        error: cores.critico,
        onError: cores.sobreDestaque,
        surface: cores.superficie,
        onSurface: cores.texto,
        onSurfaceVariant: cores.texto2,
        surfaceContainerLowest: cores.fundo,
        surfaceContainerLow: cores.superficie,
        surfaceContainer: cores.superficie,
        surfaceContainerHigh: cores.superficie2,
        surfaceContainerHighest: cores.superficie2,
        outline: cores.bordaForte,
        outlineVariant: cores.borda,
      ),
      scaffoldBackgroundColor: cores.fundo,
      textTheme: textos,
      dividerTheme: DividerThemeData(color: cores.borda, thickness: 1, space: medidas.secao),
      appBarTheme: AppBarTheme(
        backgroundColor: cores.fundo,
        foregroundColor: cores.texto,
        surfaceTintColor: cores.fundo,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textos.titleMedium,
      ),
      // Contêineres: superfície com borda fina, sem sombra (tokens.css não usa elevação).
      cardTheme: CardThemeData(
        color: cores.superficie,
        surfaceTintColor: cores.superficie,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: raioMedio,
          side: BorderSide(color: cores.borda),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: medidas.margem),
        textColor: cores.texto,
        iconColor: cores.texto2,
        shape: RoundedRectangleBorder(borderRadius: raioMedio),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cores.superficie,
        surfaceTintColor: cores.superficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(medidas.raioGrande)),
        titleTextStyle: textos.titleMedium,
        contentTextStyle: textos.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cores.superficie,
        surfaceTintColor: cores.superficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(medidas.raioGrande))),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: cores.destaque,
        contentTextStyle: textos.bodyMedium?.copyWith(color: cores.sobreDestaque),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: raioMedio),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cores.superficie,
        constraints: const BoxConstraints(minHeight: 44),
        contentPadding: EdgeInsets.symmetric(horizontal: medidas.lista, vertical: medidas.lista),
        labelStyle: textos.bodyMedium?.copyWith(color: cores.texto2),
        floatingLabelStyle: textos.bodySmall?.copyWith(color: cores.texto),
        hintStyle: textos.bodyMedium?.copyWith(color: cores.texto3),
        helperStyle: textos.bodySmall?.copyWith(color: cores.texto2),
        errorStyle: textos.bodySmall?.copyWith(color: cores.critico),
        counterStyle: textos.bodySmall?.copyWith(color: cores.texto3),
        border: bordaCampo(cores.bordaForte),
        enabledBorder: bordaCampo(cores.bordaForte),
        disabledBorder: bordaCampo(cores.borda.withValues(alpha: 0.5)),
        focusedBorder: bordaCampo(cores.foco, 2),
        errorBorder: bordaCampo(cores.critico),
        focusedErrorBorder: bordaCampo(cores.critico, 2),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: cores.texto,
        selectionColor: cores.foco.withValues(alpha: 0.3),
        selectionHandleColor: cores.foco,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: cores.destaque,
          foregroundColor: cores.sobreDestaque,
          disabledBackgroundColor: cores.superficie2,
          disabledForegroundColor: cores.texto3,
          minimumSize: alturaBotao,
          padding: paddingBotao,
          shape: formaBotao,
          textStyle: rotuloBotao,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: cores.texto,
          disabledForegroundColor: cores.texto3,
          side: BorderSide(color: cores.bordaForte),
          minimumSize: alturaBotao,
          padding: paddingBotao,
          shape: formaBotao,
          textStyle: rotuloBotao,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: cores.texto,
          disabledForegroundColor: cores.texto3,
          minimumSize: const Size(44, 44),
          padding: paddingBotao,
          shape: formaBotao,
          textStyle: rotuloBotao,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: cores.superficie2,
          foregroundColor: cores.texto,
          elevation: 0,
          minimumSize: alturaBotao,
          padding: paddingBotao,
          shape: formaBotao,
          textStyle: rotuloBotao,
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? cores.destaque : cores.bordaForte,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: cores.destaque, linearTrackColor: cores.borda),
      extensions: [cores, medidas],
    );
  }

  static const _sans = 'Geist';
  static const mono = 'GeistMono';

  /// Tipografia de tokens.css (Geist): tela 24, barra 22, subtítulo 18, corpo 15, apoio 13, rótulo mono 11.
  static TextTheme _textos(TextTheme base, CoresCofre cores) {
    final t = base.apply(fontFamily: _sans, bodyColor: cores.texto, displayColor: cores.texto);
    TextStyle? s(TextStyle? e, double tamanho, FontWeight peso, {Color? cor, double? espaco, double? altura}) =>
        e?.copyWith(fontSize: tamanho, fontWeight: peso, color: cor, letterSpacing: espaco ?? 0, height: altura);
    return t.copyWith(
      headlineSmall: s(t.headlineSmall, 24, FontWeight.w400, espaco: -0.48, altura: 1.25),
      titleLarge: s(t.titleLarge, 22, FontWeight.w400, espaco: -0.3, altura: 1.25),
      titleMedium: s(t.titleMedium, 18, FontWeight.w500, altura: 1.3),
      bodyLarge: s(t.bodyLarge, 15, FontWeight.w400, altura: 1.5),
      bodyMedium: s(t.bodyMedium, 15, FontWeight.w400, altura: 1.5),
      bodySmall: s(t.bodySmall, 13, FontWeight.w400, cor: cores.texto2, altura: 1.45),
      labelLarge: s(t.labelLarge, 15, FontWeight.w500),
      labelMedium: s(t.labelMedium, 14, FontWeight.w500),
      // Rótulo mono em caixa alta (ex.: "COFRE"), como .eyebrow de tokens.css.
      labelSmall: t.labelSmall?.copyWith(
        fontFamily: mono,
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 1.1,
        color: cores.texto3,
      ),
    );
  }
}

/// Único caminho das telas até cores, medidas, tipografia e decorações.
extension EstiloCofre on BuildContext {
  // Fallback para árvores sem TemaCofre (ex.: testes de widget com MaterialApp puro).
  CoresCofre get cores {
    final tema = Theme.of(this);
    return tema.extension<CoresCofre>() ?? (tema.brightness == Brightness.dark ? CoresCofre.escuro : CoresCofre.claro);
  }

  MedidasCofre get medidas => Theme.of(this).extension<MedidasCofre>() ?? const MedidasCofre();
  TextTheme get textos => Theme.of(this).textTheme;

  /// Dado em mono (código, origem, ids): Geist Mono 14.
  TextStyle get textoMono => textos.bodyMedium!.copyWith(fontFamily: TemaCofre.mono, fontSize: 14, height: 1.4);

  /// Contêiner padrão (painel/cartão): superfície, borda fina e raio médio.
  BoxDecoration get decoracaoCartao => BoxDecoration(
    color: cores.superficie,
    border: Border.all(color: cores.borda),
    borderRadius: BorderRadius.circular(medidas.raioMedio),
  );

  /// Contêiner rebaixado (área de câmera, bloco de código).
  BoxDecoration get decoracaoRebaixada =>
      BoxDecoration(color: cores.superficie2, borderRadius: BorderRadius.circular(medidas.raioMedio));
}
