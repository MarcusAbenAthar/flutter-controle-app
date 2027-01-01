import 'dart:convert';

import 'package:flutter/material.dart';

/// Área "Adaptações" (v36, nome e desenho do Marcus):
/// interruptores individuais, desligados por padrão — nem
/// todos precisam; quem precisa habilita. Cada um muda o app
/// de verdade na hora; nenhum é decorativo.
class Adaptacoes {
  /// Visão: fonte maior ajustável (baixa visão).
  final bool fonteMaior;
  final double escalaFonte;

  /// Visão: animações suaves sem clarão (sensibilidade à luz):
  /// tira o clarão da ponta da seta e o brilho do ponto na
  /// entrada.
  final bool semClarao;

  /// Visão: informação importante no centro (periférica
  /// reduzida): líquido/meta centralizados e maiores na home.
  final bool infoCentro;

  /// Motor: botões grandes e espaçados (tremor/precisão).
  final bool botoesGrandes;

  /// Motor: ação principal no polegar, embaixo (uma mão só).
  final bool acaoPolegar;

  /// Cognição/leitura: fonte limpa, espaçamento generoso
  /// (dislexia).
  final bool fonteLimpa;

  /// Cognição: fluxo simples e erro fácil de desfazer —
  /// excluir pede confirmação curta e oferece Desfazer.
  final bool fluxoSimples;

  /// Audição: dois canais sempre — voz vira texto na tela e
  /// texto importante tem botão de ouvir.
  final bool canaisDuplos;

  const Adaptacoes({
    this.fonteMaior = false,
    this.escalaFonte = 1.3,
    this.semClarao = false,
    this.infoCentro = false,
    this.botoesGrandes = false,
    this.acaoPolegar = false,
    this.fonteLimpa = false,
    this.fluxoSimples = false,
    this.canaisDuplos = false,
  });

  bool get algumaLigada =>
      fonteMaior ||
      semClarao ||
      infoCentro ||
      botoesGrandes ||
      acaoPolegar ||
      fonteLimpa ||
      fluxoSimples ||
      canaisDuplos;

  Adaptacoes copyWith({
    bool? fonteMaior,
    double? escalaFonte,
    bool? semClarao,
    bool? infoCentro,
    bool? botoesGrandes,
    bool? acaoPolegar,
    bool? fonteLimpa,
    bool? fluxoSimples,
    bool? canaisDuplos,
  }) => Adaptacoes(
    fonteMaior: fonteMaior ?? this.fonteMaior,
    escalaFonte: escalaFonte ?? this.escalaFonte,
    semClarao: semClarao ?? this.semClarao,
    infoCentro: infoCentro ?? this.infoCentro,
    botoesGrandes: botoesGrandes ?? this.botoesGrandes,
    acaoPolegar: acaoPolegar ?? this.acaoPolegar,
    fonteLimpa: fonteLimpa ?? this.fonteLimpa,
    fluxoSimples: fluxoSimples ?? this.fluxoSimples,
    canaisDuplos: canaisDuplos ?? this.canaisDuplos,
  );

  String paraJson() => jsonEncode({
    'fonteMaior': fonteMaior,
    'escalaFonte': escalaFonte,
    'semClarao': semClarao,
    'infoCentro': infoCentro,
    'botoesGrandes': botoesGrandes,
    'acaoPolegar': acaoPolegar,
    'fonteLimpa': fonteLimpa,
    'fluxoSimples': fluxoSimples,
    'canaisDuplos': canaisDuplos,
  });

  static Adaptacoes deJson(String? fonte) {
    if (fonte == null || fonte.isEmpty) return const Adaptacoes();
    try {
      final m = jsonDecode(fonte) as Map<String, dynamic>;
      bool b(String k) => m[k] == true;
      return Adaptacoes(
        fonteMaior: b('fonteMaior'),
        escalaFonte: ((m['escalaFonte'] as num?)?.toDouble() ?? 1.3).clamp(
          1.1,
          1.6,
        ),
        semClarao: b('semClarao'),
        infoCentro: b('infoCentro'),
        botoesGrandes: b('botoesGrandes'),
        acaoPolegar: b('acaoPolegar'),
        fonteLimpa: b('fonteLimpa'),
        fluxoSimples: b('fluxoSimples'),
        canaisDuplos: b('canaisDuplos'),
      );
    } catch (_) {
      return const Adaptacoes();
    }
  }
}

/// Acesso às adaptações vigentes em qualquer tela.
class AdaptacoesScope extends InheritedWidget {
  final Adaptacoes adaptacoes;
  final ValueNotifier<Adaptacoes> notifier;
  const AdaptacoesScope({
    super.key,
    required this.adaptacoes,
    required this.notifier,
    required super.child,
  });

  static Adaptacoes de(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AdaptacoesScope>()
          ?.adaptacoes ??
      const Adaptacoes();

  static ValueNotifier<Adaptacoes>? notifierDe(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AdaptacoesScope>()?.notifier;

  @override
  bool updateShouldNotify(AdaptacoesScope antigo) =>
      antigo.adaptacoes != adaptacoes;
}
