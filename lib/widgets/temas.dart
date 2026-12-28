import 'package:flutter/material.dart';

/// Paletas curadas do app (v36, decisão do Marcus): 6 temas,
/// cada um com versão clara e escura; o modo automático por
/// horário (06h–18h claro) vale em todos. Não é seletor livre
/// de cor: cada paleta foi montada e conferida em contraste.
enum PaletaTema {
  padrao('padrao', 'Padrão'),
  azulNoite('azul_noite', 'Azul noite'),
  ambar('ambar', 'Âmbar'),
  grafite('grafite', 'Grafite'),
  daltonismo('daltonismo', 'Daltonismo'),
  altoContraste('alto_contraste', 'Alto contraste');

  final String id;
  final String nome;
  const PaletaTema(this.id, this.nome);

  static PaletaTema de(String? id) =>
      values.firstWhere((p) => p.id == id, orElse: () => PaletaTema.padrao);
}

/// Cores de uma paleta num brilho. [lucro]/[prejuizo] são o par
/// semântico ganho/perda; no tema Daltonismo eles são azul e
/// laranja (distinguíveis em protanopia, deuteranopia e
/// tritanopia) e [sinalComSimbolo] exige ▲▼/+/− junto do valor,
/// nunca só a cor. [grafico] é a sequência das fatias/barras.
class CoresPaleta {
  final Color fundo;
  final Color superficie;
  final Color superficieAlta;
  final Color primario;
  final Color sobrePrimario;
  final Color primarioContainer;
  final Color sobrePrimarioContainer;
  final Color texto;
  final Color textoSuave;
  final Color borda;
  final Color erro;
  final Color lucro;
  final Color prejuizo;
  final List<Color> grafico;
  final bool sinalComSimbolo;
  const CoresPaleta({
    required this.fundo,
    required this.superficie,
    required this.superficieAlta,
    required this.primario,
    required this.sobrePrimario,
    required this.primarioContainer,
    required this.sobrePrimarioContainer,
    required this.texto,
    required this.textoSuave,
    required this.borda,
    required this.erro,
    required this.lucro,
    required this.prejuizo,
    required this.grafico,
    this.sinalComSimbolo = false,
  });
}

const _graficoPadrao = [
  Color(0xFF18D6B0),
  Color(0xFF4EA8FF),
  Color(0xFFF59E0B),
  Color(0xFFFF7A59),
  Color(0xFFB388FF),
  Color(0xFF69F0AE),
  Color(0xFFFFD54F),
  Color(0xFF64B5F6),
];

/// Okabe–Ito: sequência segura para os tipos principais de
/// daltonismo (azul, laranja, verde-azulado, rosa, amarelo...).
const _graficoDaltonismo = [
  Color(0xFF0072B2),
  Color(0xFFE69F00),
  Color(0xFF009E73),
  Color(0xFFCC79A7),
  Color(0xFF56B4E9),
  Color(0xFFD55E00),
  Color(0xFFF0E442),
  Color(0xFF000000),
];

CoresPaleta coresDaPaleta(PaletaTema paleta, bool escuro) =>
    switch ((paleta, escuro)) {
      // Padrão: identidade atual do app (v13), intacta.
      (PaletaTema.padrao, true) => const CoresPaleta(
        fundo: Color(0xFF0F1115),
        superficie: Color(0xFF171B21),
        superficieAlta: Color(0xFF1E242D),
        primario: Color(0xFF18D6B0),
        sobrePrimario: Color(0xFF04231C),
        primarioContainer: Color(0xFF0B3B30),
        sobrePrimarioContainer: Color(0xFF8CF0D8),
        texto: Color(0xFFEDF5FF),
        textoSuave: Color(0xFF9AA9B9),
        borda: Color(0xFF26303B),
        erro: Color(0xFFFF8A80),
        lucro: Color(0xFF18D6B0),
        prejuizo: Color(0xFFFF8A80),
        grafico: _graficoPadrao,
      ),
      (PaletaTema.padrao, false) => const CoresPaleta(
        fundo: Color(0xFFF4F7F7),
        superficie: Colors.white,
        superficieAlta: Color(0xFFEAF1F0),
        primario: Color(0xFF0A7A63),
        sobrePrimario: Colors.white,
        primarioContainer: Color(0xFFD9F5EE),
        sobrePrimarioContainer: Color(0xFF06473A),
        texto: Color(0xFF12202B),
        textoSuave: Color(0xFF5B6B7A),
        borda: Color(0xFFDCE6E4),
        erro: Color(0xFFB3261E),
        lucro: Color(0xFF0A7A63),
        prejuizo: Color(0xFFB3261E),
        grafico: _graficoPadrao,
      ),
      (PaletaTema.azulNoite, true) => const CoresPaleta(
        fundo: Color(0xFF0B1220),
        superficie: Color(0xFF121C2E),
        superficieAlta: Color(0xFF1A2740),
        primario: Color(0xFF5EB1FF),
        sobrePrimario: Color(0xFF04182E),
        primarioContainer: Color(0xFF123A5E),
        sobrePrimarioContainer: Color(0xFFB9DCFF),
        texto: Color(0xFFEAF2FF),
        textoSuave: Color(0xFF9DB2CC),
        borda: Color(0xFF24334D),
        erro: Color(0xFFFF8A80),
        lucro: Color(0xFF5EB1FF),
        prejuizo: Color(0xFFFF8A80),
        grafico: [
          Color(0xFF5EB1FF),
          Color(0xFF18D6B0),
          Color(0xFFB388FF),
          Color(0xFFFFB340),
          Color(0xFF4DD0E1),
          Color(0xFFFF7A59),
          Color(0xFF9FA8DA),
          Color(0xFF69F0AE),
        ],
      ),
      (PaletaTema.azulNoite, false) => const CoresPaleta(
        fundo: Color(0xFFEEF4FB),
        superficie: Colors.white,
        superficieAlta: Color(0xFFDCE9F7),
        primario: Color(0xFF0B5FA5),
        sobrePrimario: Colors.white,
        primarioContainer: Color(0xFFD3E7FA),
        sobrePrimarioContainer: Color(0xFF073A66),
        texto: Color(0xFF10233A),
        textoSuave: Color(0xFF4E637C),
        borda: Color(0xFFC9D9EC),
        erro: Color(0xFFB3261E),
        lucro: Color(0xFF0B5FA5),
        prejuizo: Color(0xFFB3261E),
        grafico: [
          Color(0xFF0B5FA5),
          Color(0xFF0A7A63),
          Color(0xFF6A4FC8),
          Color(0xFF9A5B00),
          Color(0xFF00838F),
          Color(0xFFC2410C),
          Color(0xFF3949AB),
          Color(0xFF2E7D32),
        ],
      ),
      (PaletaTema.ambar, true) => const CoresPaleta(
        fundo: Color(0xFF171208),
        superficie: Color(0xFF211A10),
        superficieAlta: Color(0xFF2C2214),
        primario: Color(0xFFFFB340),
        sobrePrimario: Color(0xFF2E1B00),
        primarioContainer: Color(0xFF4A3205),
        sobrePrimarioContainer: Color(0xFFFFD9A0),
        texto: Color(0xFFFFF3E0),
        textoSuave: Color(0xFFC9B294),
        borda: Color(0xFF3D2F1B),
        erro: Color(0xFFFF8A80),
        lucro: Color(0xFFFFB340),
        prejuizo: Color(0xFFFF8A80),
        grafico: [
          Color(0xFFFFB340),
          Color(0xFF18D6B0),
          Color(0xFFFF7A59),
          Color(0xFF4EA8FF),
          Color(0xFFFFD54F),
          Color(0xFFB388FF),
          Color(0xFF69F0AE),
          Color(0xFFFFAB91),
        ],
      ),
      (PaletaTema.ambar, false) => const CoresPaleta(
        fundo: Color(0xFFFBF3E4),
        superficie: Colors.white,
        superficieAlta: Color(0xFFF3E4C8),
        primario: Color(0xFF9A5B00),
        sobrePrimario: Colors.white,
        primarioContainer: Color(0xFFFFE3B3),
        sobrePrimarioContainer: Color(0xFF4A2E00),
        texto: Color(0xFF2B1D08),
        textoSuave: Color(0xFF6E5A3E),
        borda: Color(0xFFE8D5B5),
        erro: Color(0xFFB3261E),
        lucro: Color(0xFF9A5B00),
        prejuizo: Color(0xFFB3261E),
        grafico: [
          Color(0xFF9A5B00),
          Color(0xFF0A7A63),
          Color(0xFFC2410C),
          Color(0xFF0B5FA5),
          Color(0xFFB8860B),
          Color(0xFF6A4FC8),
          Color(0xFF2E7D32),
          Color(0xFFAD1457),
        ],
      ),
      (PaletaTema.grafite, true) => const CoresPaleta(
        fundo: Color(0xFF101114),
        superficie: Color(0xFF1A1B1F),
        superficieAlta: Color(0xFF24262B),
        primario: Color(0xFFE8EAED),
        sobrePrimario: Color(0xFF101114),
        primarioContainer: Color(0xFF33363D),
        sobrePrimarioContainer: Color(0xFFF2F3F5),
        texto: Color(0xFFF2F3F5),
        textoSuave: Color(0xFFA7ABB3),
        borda: Color(0xFF2E3036),
        erro: Color(0xFFFF8A80),
        lucro: Color(0xFFF2F3F5),
        prejuizo: Color(0xFF8A8F98),
        grafico: [
          Color(0xFFE8EAED),
          Color(0xFF9AA0A8),
          Color(0xFF6B7078),
          Color(0xFFC9CDD3),
          Color(0xFF7D828B),
          Color(0xFFB4B9C0),
          Color(0xFF565B63),
          Color(0xFFD8DBDF),
        ],
      ),
      (PaletaTema.grafite, false) => const CoresPaleta(
        fundo: Color(0xFFF2F2F3),
        superficie: Colors.white,
        superficieAlta: Color(0xFFE4E5E7),
        primario: Color(0xFF2B2F36),
        sobrePrimario: Colors.white,
        primarioContainer: Color(0xFFDEE0E3),
        sobrePrimarioContainer: Color(0xFF17191D),
        texto: Color(0xFF17191D),
        textoSuave: Color(0xFF5A5E66),
        borda: Color(0xFFD8D9DC),
        erro: Color(0xFFB3261E),
        lucro: Color(0xFF17191D),
        prejuizo: Color(0xFF8A8F98),
        grafico: [
          Color(0xFF2B2F36),
          Color(0xFF7D828B),
          Color(0xFFA7ABB3),
          Color(0xFF4A4E56),
          Color(0xFF9AA0A8),
          Color(0xFF5F646D),
          Color(0xFFC2C6CC),
          Color(0xFF383C43),
        ],
      ),
      // Daltonismo: azul × laranja (Okabe–Ito), símbolo junto
      // do sinal sempre. Erro também laranja, nunca vermelho
      // contra verde.
      (PaletaTema.daltonismo, true) => const CoresPaleta(
        fundo: Color(0xFF101418),
        superficie: Color(0xFF181E24),
        superficieAlta: Color(0xFF212930),
        primario: Color(0xFF56B4E9),
        sobrePrimario: Color(0xFF04263B),
        primarioContainer: Color(0xFF0B3A56),
        sobrePrimarioContainer: Color(0xFFBFE6FB),
        texto: Color(0xFFF2F5F7),
        textoSuave: Color(0xFFA9B6C2),
        borda: Color(0xFF2A343E),
        erro: Color(0xFFE69F00),
        lucro: Color(0xFF56B4E9),
        prejuizo: Color(0xFFE69F00),
        grafico: _graficoDaltonismo,
        sinalComSimbolo: true,
      ),
      (PaletaTema.daltonismo, false) => const CoresPaleta(
        fundo: Color(0xFFF4F7F9),
        superficie: Colors.white,
        superficieAlta: Color(0xFFE1EBF2),
        primario: Color(0xFF0072B2),
        sobrePrimario: Colors.white,
        primarioContainer: Color(0xFFCFE9F7),
        sobrePrimarioContainer: Color(0xFF003A5C),
        texto: Color(0xFF12202B),
        textoSuave: Color(0xFF4E5E6E),
        borda: Color(0xFFD3DFE8),
        erro: Color(0xFF9C5700),
        lucro: Color(0xFF0072B2),
        prejuizo: Color(0xFF9C5700),
        grafico: _graficoDaltonismo,
        sinalComSimbolo: true,
      ),
      // Alto contraste: baixa visão e sol forte. Fundo puro,
      // texto puro, borda forte, primário saturado.
      (PaletaTema.altoContraste, true) => const CoresPaleta(
        fundo: Colors.black,
        superficie: Color(0xFF0A0A0A),
        superficieAlta: Color(0xFF1A1A1A),
        primario: Color(0xFFFFD700),
        sobrePrimario: Colors.black,
        primarioContainer: Color(0xFF3A3200),
        sobrePrimarioContainer: Color(0xFFFFE97A),
        texto: Colors.white,
        textoSuave: Color(0xFFE8E8E8),
        borda: Color(0xFF8A8A8A),
        erro: Color(0xFFFF6B5E),
        lucro: Color(0xFF00E676),
        prejuizo: Color(0xFFFF6B5E),
        grafico: [
          Color(0xFFFFD700),
          Color(0xFF00E5FF),
          Color(0xFFFF6B5E),
          Color(0xFF00E676),
          Color(0xFFFF40FF),
          Color(0xFFFFFFFF),
          Color(0xFFFF9100),
          Color(0xFF69F0AE),
        ],
        sinalComSimbolo: true,
      ),
      (PaletaTema.altoContraste, false) => const CoresPaleta(
        fundo: Colors.white,
        superficie: Colors.white,
        superficieAlta: Color(0xFFF0F0F0),
        primario: Color(0xFF0000CC),
        sobrePrimario: Colors.white,
        primarioContainer: Color(0xFFD6D6FF),
        sobrePrimarioContainer: Color(0xFF000066),
        texto: Colors.black,
        textoSuave: Color(0xFF262626),
        borda: Color(0xFF595959),
        erro: Color(0xFFB00020),
        lucro: Color(0xFF006400),
        prejuizo: Color(0xFFB00020),
        grafico: [
          Color(0xFF0000CC),
          Color(0xFFB00020),
          Color(0xFF006400),
          Color(0xFF7B1FA2),
          Color(0xFF9C5700),
          Color(0xFF000000),
          Color(0xFF00838F),
          Color(0xFFAD1457),
        ],
        sinalComSimbolo: true,
      ),
    };

/// Extensão de tema com o par lucro/prejuízo e a sequência de
/// gráfico da paleta vigente.
class CoresControle extends ThemeExtension<CoresControle> {
  final Color lucro;
  final Color prejuizo;
  final List<Color> grafico;
  final bool sinalComSimbolo;
  const CoresControle({
    required this.lucro,
    required this.prejuizo,
    required this.grafico,
    required this.sinalComSimbolo,
  });

  factory CoresControle.de(CoresPaleta c) => CoresControle(
    lucro: c.lucro,
    prejuizo: c.prejuizo,
    grafico: c.grafico,
    sinalComSimbolo: c.sinalComSimbolo,
  );

  /// Prefixo de sinal quando a paleta exige símbolo: lucro
  /// "▲ +", prejuízo "▼ −", zero sem símbolo. Fora dessas
  /// paletas, vazio (o valor já traz o − quando negativo).
  String prefixoSinal(double valor) {
    if (!sinalComSimbolo || valor == 0) return '';
    return valor > 0 ? '▲ +' : '▼ ';
  }

  @override
  CoresControle copyWith({
    Color? lucro,
    Color? prejuizo,
    List<Color>? grafico,
    bool? sinalComSimbolo,
  }) => CoresControle(
    lucro: lucro ?? this.lucro,
    prejuizo: prejuizo ?? this.prejuizo,
    grafico: grafico ?? this.grafico,
    sinalComSimbolo: sinalComSimbolo ?? this.sinalComSimbolo,
  );

  @override
  CoresControle lerp(CoresControle? outro, double t) {
    if (outro == null) return this;
    return CoresControle(
      lucro: Color.lerp(lucro, outro.lucro, t)!,
      prejuizo: Color.lerp(prejuizo, outro.prejuizo, t)!,
      grafico: [
        for (var i = 0; i < grafico.length; i++)
          Color.lerp(grafico[i], outro.grafico[i % outro.grafico.length], t)!,
      ],
      sinalComSimbolo: t < 0.5 ? sinalComSimbolo : outro.sinalComSimbolo,
    );
  }
}

extension CoresControleX on ThemeData {
  CoresControle get cores =>
      extension<CoresControle>() ??
      CoresControle.de(
        coresDaPaleta(PaletaTema.padrao, brightness == Brightness.dark),
      );
}
