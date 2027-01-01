import 'package:flutter/material.dart';

/// Textos/rótulos configuráveis (v16): padrões embutidos no app e,
/// quando existir, documento `configuracao/textos` no Firestore com
/// campos texto (chave -> novo rótulo). Ajuste básico de texto passa
/// a valer sem novo APK; estrutura, cálculo e comportamento não.
/// Sem documento, sem rede ou com erro: valem os padrões abaixo,
/// misturados com o último cache bom salvo no aparelho.
class TextosApp {
  final Map<String, String> _valores;
  const TextosApp(this._valores);

  static const padroes = <String, String>{
    'app.kicker': 'CONTROLE FINANCEIRO',
    'app.nome': 'Controle Diário',
    'nav.hoje': 'Hoje',
    'nav.lancamentos': 'Lançamentos',
    'nav.corridas': 'Corridas',
    'nav.relatorios': 'Relatórios',
    'nav.orcamento': 'Orçamento',
    'nav.conta': 'Conta',
    'nav.dirigindo': 'Dirigindo',
    'lancamentos.titulo': 'Lançamento do dia',
    'lancamentos.subtitulo': 'Ganhos, despesas e KM do dia.',
    'lancamentos.ganhos': 'Ganhos',
    'lancamentos.despesas': 'Despesas',
    'lancamentos.historico': 'Histórico',
    'copiloto.titulo': 'Copiloto',
    'copiloto.subtitulo':
        'Conta local sobre os seus dias. Sem custo, sem rede.',
    'copiloto.ritmo': 'Ritmo do pagamento',
    'copiloto.rsKm': 'R\$/km dos apps',
    'copiloto.diasSemana': 'Melhor e pior dia',
    'copiloto.semDados': 'Ainda juntando seus dias pra opinar.',
    'relatorios.titulo': 'Relatórios',
    'relatorios.visaoGeral': 'Visão geral',
    'relatorios.equilibrio': 'Ponto de equilíbrio',
    'relatorios.comparativo': 'Semana atual × anterior',
    'relatorios.melhorDia': 'Melhor dia da semana',
    'relatorios.lucroPeriodo': 'Lucro líquido por período',
    'relatorios.custos': 'Composição dos custos',
    'relatorios.resumoPeriodo': 'Resumo por período',
    'orcamento.titulo': 'Orçamento de viagem particular',
    'orcamento.subtitulo': 'Preço final e R\$/km para passar ao cliente.',
    'orcamento.textoCliente': 'Texto para o cliente',
    'orcamento.configuracoes': 'Suas configurações',
    'dirigindo.semVoz': 'Sem voz? Digite o valor da corrida:',
    'dirigindo.confirmacaoFalada': 'Confirmação falada',
    'conta.titulo': 'Conta e configurações',
    'conta.suaConta': 'Sua conta',
    'conta.aparencia': 'Aparência',
    'conta.lembrete': 'Lembrete de encerramento',
    'conta.leitura': 'Leitura automática de corrida',
    'conta.backup': 'Backup',
    'conta.dados': 'Dados',
  };

  static const padrao = TextosApp(padroes);

  String texto(String chave) => _valores[chave] ?? padroes[chave] ?? chave;

  /// Mistura um mapa remoto/cache (parcial ou vazio) sobre os
  /// padrões. Só aceita chaves conhecidas com texto não vazio, para
  /// um documento errado nunca apagar um rótulo da tela.
  factory TextosApp.mesclar(Map<String, dynamic>? remoto) {
    if (remoto == null || remoto.isEmpty) return padrao;
    final valores = Map<String, String>.from(padroes);
    for (final e in remoto.entries) {
      final v = e.value;
      if (v is String && v.trim().isNotEmpty && padroes.containsKey(e.key)) {
        valores[e.key] = v.trim();
      }
    }
    return TextosApp(valores);
  }

  /// Só o que difere do padrão (para o cache local ficar enxuto).
  Map<String, String> get diferencas => {
    for (final e in _valores.entries)
      if (padroes[e.key] != e.value) e.key: e.value,
  };
}

/// Disponibiliza os textos atuais para as telas. Sem o escopo
/// (testes/previews), valem os padrões embutidos.
class TextosScope extends InheritedWidget {
  final TextosApp textos;
  const TextosScope({super.key, required this.textos, required super.child});

  static TextosApp de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TextosScope>()?.textos ??
      TextosApp.padrao;

  @override
  bool updateShouldNotify(TextosScope old) => textos != old.textos;
}

extension TextoContexto on BuildContext {
  String texto(String chave) => TextosScope.de(this).texto(chave);
}
