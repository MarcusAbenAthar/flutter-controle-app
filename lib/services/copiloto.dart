import '../models/lancamento.dart';
import 'orcamento.dart';
import 'relatorios.dart';

/// Copiloto financeiro (v17): estatística local sobre os lançamentos
/// do próprio motorista. Sem IA generativa, sem rede, sem custo de
/// uso: é conta sobre dados que já estão no aparelho.
///
/// Três avisos, sempre com número e amostra:
/// 1. Ritmo do pagamento semanal no ciclo 6+1 (mesma janela e mesmo
///    alvo do ponto de equilíbrio: bruto dos 6 dias de trabalho
///    contra custo do carro + combustível; particular/bônus entra
///    no bruto, como no modelo aprovado).
/// 2. R$/km dos apps neste ciclo contra o ciclo anterior (só
///    Uber/99 no numerador; particular fora do R$/km).
/// 3. Melhor e pior dia da semana por líquido médio, só com dias
///    que têm lançamento e amostra mínima de 2 por dia da semana.
///
/// Sem dado suficiente, o aviso vem vazio ([AvisoCopiloto.texto]
/// null) e a tela mostra o estado honesto. Nunca inventa número.

/// Amostra mínima de ocorrências para afirmar melhor/pior dia.
const int amostraMinimaDiaSemana = 2;

/// v30: abaixo disso, projetar sobra do ciclo é chute com cara
/// de fato (feedback 24/12: "sobra R$ 1.037,76" projetada de
/// 1 dia trabalhado). Com base fraca o copiloto mostra a falta
/// atual e o necessário por dia — conta conferível — sem
/// projetar fechamento.
const int diasMinimosProjecao = 3;

class AvisoCopiloto {
  /// Rótulo curto do aviso (chave de texto configurável na tela).
  final String chaveTitulo;

  /// Frase pronta com os números, ou null sem dado suficiente.
  final String? texto;

  /// Linha de apoio com a base/amostra da conta.
  final String? detalhe;

  const AvisoCopiloto(this.chaveTitulo, this.texto, [this.detalhe]);

  bool get temDados => texto != null;
}

class Copiloto {
  final AvisoCopiloto ritmoPagamento;
  final AvisoCopiloto rsKmCiclo;
  final AvisoCopiloto diasSemana;

  const Copiloto(this.ritmoPagamento, this.rsKmCiclo, this.diasSemana);

  List<AvisoCopiloto> get avisos =>
      [ritmoPagamento, rsKmCiclo, diasSemana];

  bool get temAlgumDado => avisos.any((a) => a.temDados);

  /// Resumo falado para o comando de voz ("como tô?"): só os avisos
  /// com dado; sem nenhum, frase honesta de histórico curto.
  String get resumoFalado {
    final frases = [
      for (final a in avisos)
        if (a.texto != null) a.texto!,
    ];
    if (frases.isEmpty) {
      return 'Ainda estou juntando seus dias para opinar. '
          'Lance alguns dias e pergunte de novo.';
    }
    return frases.join(' ');
  }
}

DateTime _dia(DateTime d) => DateTime(d.year, d.month, d.day);

/// Lançamentos com trabalho de verdade (ganho ou km), por data.
Map<DateTime, Lancamento> _trabalhados(List<Lancamento> dias) {
  final mapa = <DateTime, Lancamento>{};
  for (final dia in dias) {
    final data = DateTime.tryParse(dia.data);
    if (data == null) continue;
    if (dia.totalBruto <= 0 && dia.km <= 0) continue;
    mapa[_dia(data)] = dia;
  }
  return mapa;
}

/// 1. Ritmo do pagamento: projeta o fechamento do ciclo 6+1 pelo
/// ritmo médio dos dias já trabalhados neste ciclo.
///
/// - Ritmo = (bruto − combustível) por dia trabalhado, para o alvo
///   projetado ser comparável ao ponto de equilíbrio (carro +
///   combustível): sobra projetada = bruto projetado − alvo
///   projetado, com o combustível dos dias restantes projetado no
///   mesmo ritmo.
/// - Dias restantes são os dias de trabalho do ciclo depois de
///   hoje (o dia do pagamento não conta). Dia já decorrido sem
///   lançamento (folga) não entra no ritmo, mas também não volta:
///   a projeção supõe trabalho em todos os dias restantes.
/// - Hoje, se já tem lançamento, conta como dia trabalhado no ritmo
///   (dia parcial puxa o ritmo para baixo até fechar; a amostra
///   aparece no detalhe).
class RitmoPagamento {
  final int diasTrabalhados;
  final int diasRestantes;
  final double ritmoLiquidoCombustivelDia;
  final double brutoAtual;
  final double sobraProjetada;
  final double faltaAtual;
  final double necessarioPorDiaRestante;
  final DateTime vencimento;

  const RitmoPagamento({
    required this.diasTrabalhados,
    required this.diasRestantes,
    required this.ritmoLiquidoCombustivelDia,
    required this.brutoAtual,
    required this.sobraProjetada,
    required this.faltaAtual,
    required this.necessarioPorDiaRestante,
    required this.vencimento,
  });

  bool get fechaNoRitmo => sobraProjetada >= 0;

  /// v30: menos de 3 dias trabalhados no ciclo não sustenta
  /// projeção de sobra/falta no fechamento.
  bool get baseFraca => diasTrabalhados < diasMinimosProjecao;
}

RitmoPagamento? calcularRitmoPagamento(
    List<Lancamento> dias, ConfigMotorista config, String hojeIso) {
  final eq = calcularPontoEquilibrioSemana(dias, config, hojeIso);
  final hoje = _dia(DateTime.parse(hojeIso));
  final trabalhados = _trabalhados(dias);
  var qtd = 0;
  for (var d = eq.inicioCiclo;
      d.isBefore(eq.vencimento) && !d.isAfter(hoje);
      d = d.add(const Duration(days: 1))) {
    if (trabalhados.containsKey(d)) qtd++;
  }
  if (qtd == 0) return null;

  // Dias de trabalho do ciclo depois de hoje (pagamento fora).
  var restantes = 0;
  for (var d = hoje.add(const Duration(days: 1));
      d.isBefore(eq.vencimento);
      d = d.add(const Duration(days: 1))) {
    restantes++;
  }

  // Somas do ciclo até hoje (lançamento com data futura dentro do
  // ciclo não entra no ritmo).
  var brutoAtual = 0.0;
  var combAtual = 0.0;
  for (final dia in dias) {
    final data = DateTime.tryParse(dia.data);
    if (data == null) continue;
    final d = _dia(data);
    if (d.isBefore(eq.inicioCiclo) ||
        !d.isBefore(eq.vencimento) ||
        d.isAfter(hoje)) {
      continue;
    }
    brutoAtual += dia.totalBruto;
    combAtual += dia.combustivel;
  }
  final ritmoBruto = brutoAtual / qtd;
  final ritmoComb = combAtual / qtd;
  final brutoProjetado = brutoAtual + ritmoBruto * restantes;
  final alvoProjetado =
      eq.custoCarro + combAtual + ritmoComb * restantes;
  final sobra = brutoProjetado - alvoProjetado;
  final faltaAtual = eq.custoCarro + combAtual - brutoAtual;
  final necessario = restantes > 0
      ? (alvoProjetado - brutoAtual) / restantes
      : (faltaAtual > 0 ? faltaAtual : 0.0);
  return RitmoPagamento(
    diasTrabalhados: qtd,
    diasRestantes: restantes,
    ritmoLiquidoCombustivelDia: ritmoBruto - ritmoComb,
    brutoAtual: brutoAtual,
    sobraProjetada: sobra,
    faltaAtual: faltaAtual > 0 ? faltaAtual : 0,
    necessarioPorDiaRestante: necessario < 0 ? 0 : necessario,
    vencimento: eq.vencimento,
  );
}

AvisoCopiloto _avisoRitmo(
    List<Lancamento> dias, ConfigMotorista config, String hojeIso) {
  const chave = 'copiloto.ritmo';
  final r = calcularRitmoPagamento(dias, config, hojeIso);
  if (r == null) return const AvisoCopiloto(chave, null);
  final diasTxt = r.diasTrabalhados == 1
      ? '1 dia trabalhado'
      : '${r.diasTrabalhados} dias trabalhados';
  // Base explícita: bruto do ciclo contra carro+combustível.
  // Não é o balanço de saldo em conta que o Marcus acompanha
  // fora do app — rotular evita parecer a mesma conta (v30).
  final detalhe = 'Ritmo de ${brl(r.ritmoLiquidoCombustivelDia)}/dia '
      'após o combustível, em $diasTxt deste ciclo. '
      'Base: bruto do ciclo contra carro + combustível '
      '(não é saldo em conta).';
  if (r.diasRestantes > 0 && r.baseFraca) {
    final restantesTxt = r.diasRestantes == 1
        ? '1 dia de trabalho'
        : '${r.diasRestantes} dias de trabalho';
    return AvisoCopiloto(
      chave,
      'Base fraca para projetar ($diasTxt): '
          '${r.faltaAtual > 0 ? 'faltam ${brl(r.faltaAtual)}' : 'ciclo já coberto'} '
          'para carro + combustível, restam $restantesTxt'
          '${r.faltaAtual > 0 ? ' — ${brl(r.necessarioPorDiaRestante)} de bruto por dia fecha a conta' : ''}.',
      detalhe,
    );
  }
  if (r.diasRestantes == 0) {
    return AvisoCopiloto(
      chave,
      r.fechaNoRitmo
          ? 'Ciclo fechado: o pagamento fecha com '
              '${brl(r.sobraProjetada)} de sobra.'
          : 'Ciclo fechado: faltaram ${brl(-r.sobraProjetada)} '
              'para o pagamento.',
      detalhe,
    );
  }
  final restantesTxt = r.diasRestantes == 1
      ? '1 dia de trabalho'
      : '${r.diasRestantes} dias de trabalho';
  if (r.fechaNoRitmo) {
    return AvisoCopiloto(
      chave,
      'No ritmo atual, o pagamento fecha com '
          '${brl(r.sobraProjetada)} de sobra.',
      '$detalhe Restam $restantesTxt.',
    );
  }
  return AvisoCopiloto(
    chave,
    'No ritmo atual, faltam ${brl(-r.sobraProjetada)} para o '
        'pagamento em $restantesTxt: precisa de '
        '${brl(r.necessarioPorDiaRestante)} de bruto por dia.',
    detalhe,
  );
}

/// 2. R$/km dos apps: ciclo atual (dias de trabalho até hoje)
/// contra o ciclo anterior completo (6 dias antes do início deste).
class RsKmCiclo {
  /// R$/km só apps (Uber/99), modelo aprovado.
  final double atual;
  final double anterior;
  final double kmAtual;
  final double kmAnterior;

  /// v30: R$/km com particular/bônus somado, rotulado à parte.
  /// O Marcus confere o dia com particular dentro (R$ 1,95/km
  /// no fechamento dele contra R$ 1,76 só apps): mostrar os
  /// dois, cada um dizendo o que entra, sem número órfão.
  final double atualComParticular;
  final double anteriorComParticular;

  const RsKmCiclo(this.atual, this.anterior, this.kmAtual, this.kmAnterior,
      {this.atualComParticular = 0, this.anteriorComParticular = 0});

  double get delta => atual - anterior;
  double? get variacaoPercentual =>
      anterior == 0 ? null : delta / anterior.abs() * 100;
}

RsKmCiclo? calcularRsKmCiclo(
    List<Lancamento> dias, ConfigMotorista config, String hojeIso) {
  final vencimento =
      proximoVencimento(hojeIso, config.diaVencimentoSemana);
  final inicioAtual = vencimento.subtract(const Duration(days: 6));
  final inicioAnterior = inicioAtual.subtract(const Duration(days: 7));
  // 6 dias de trabalho do ciclo anterior: o dia do pagamento
  // anterior (véspera do início deste ciclo) fica fora.
  final fimAnterior = inicioAtual.subtract(const Duration(days: 2));
  final hoje = _dia(DateTime.parse(hojeIso));

  var appsAtual = 0.0, kmAtual = 0.0, appsAnterior = 0.0, kmAnterior = 0.0;
  var totalAtual = 0.0, totalAnterior = 0.0;
  for (final dia in dias) {
    final data = DateTime.tryParse(dia.data);
    if (data == null) continue;
    final d = _dia(data);
    if (!d.isBefore(inicioAtual) && d.isBefore(vencimento) && !d.isAfter(hoje)) {
      // Só dia completo (km lançado): importado sem km fora
      // dos dois R$/km, apps e com particular.
      if (dia.completo) {
        appsAtual += dia.bruto;
        totalAtual += dia.totalBruto;
      }
      kmAtual += dia.km;
    } else if (!d.isBefore(inicioAnterior) && !d.isAfter(fimAnterior)) {
      if (dia.completo) {
        appsAnterior += dia.bruto;
        totalAnterior += dia.totalBruto;
      }
      kmAnterior += dia.km;
    }
  }
  if (kmAtual <= 0 || kmAnterior <= 0) return null;
  return RsKmCiclo(
    appsAtual / kmAtual,
    appsAnterior / kmAnterior,
    kmAtual,
    kmAnterior,
    atualComParticular: totalAtual / kmAtual,
    anteriorComParticular: totalAnterior / kmAnterior,
  );
}

AvisoCopiloto _avisoRsKm(
    List<Lancamento> dias, ConfigMotorista config, String hojeIso) {
  const chave = 'copiloto.rsKm';
  final r = calcularRsKmCiclo(dias, config, hojeIso);
  if (r == null) return const AvisoCopiloto(chave, null);
  final variacao = r.variacaoPercentual;
  final comparacao = variacao == null
      ? 'ciclo anterior sem ganho nos apps para comparar'
      : variacao == 0
          ? 'igual ao ciclo anterior'
          : '${variacao.abs().toStringAsFixed(0)}% '
              '${variacao > 0 ? 'acima' : 'abaixo'} do ciclo anterior '
              '(${brl(r.anterior)}/km)';
  return AvisoCopiloto(
    chave,
    'R\$/km neste ciclo: ${brl(r.atual)}/km só apps, '
        '${brl(r.atualComParticular)}/km com particular. '
        'Só apps está $comparacao.',
    'Base: ${numeroBr(r.kmAtual, casas: 0)} km neste ciclo, '
        '${numeroBr(r.kmAnterior, casas: 0)} km no anterior, '
        'só dias com km lançado. Particular/bônus entra só '
        'no segundo número.',
  );
}

/// 3. Melhor e pior dia da semana por líquido médio.
class DiaSemanaLiquido {
  final int diaSemana; // DateTime.monday..sunday
  final double liquidoMedio;
  final int ocorrencias;

  const DiaSemanaLiquido(this.diaSemana, this.liquidoMedio, this.ocorrencias);
}

const nomesDiaSemana = {
  DateTime.monday: 'segunda',
  DateTime.tuesday: 'terça',
  DateTime.wednesday: 'quarta',
  DateTime.thursday: 'quinta',
  DateTime.friday: 'sexta',
  DateTime.saturday: 'sábado',
  DateTime.sunday: 'domingo',
};

/// Médias por dia da semana só com amostra mínima; ordenadas da
/// maior para a menor. Vazia ou com 1 item = sem afirmação possível.
List<DiaSemanaLiquido> liquidoMedioPorDiaSemana(List<Lancamento> dias) {
  final soma = <int, double>{};
  final qtd = <int, int>{};
  // v30: líquido médio só de dia completo. Dia importado sem
  // despesas tem "líquido" = faturamento e inflava a média.
  for (final dia in _trabalhados(dias).values.where((d) => d.completo)) {
    final data = DateTime.parse(dia.data);
    soma[data.weekday] = (soma[data.weekday] ?? 0) + dia.liquido;
    qtd[data.weekday] = (qtd[data.weekday] ?? 0) + 1;
  }
  final lista = [
    for (var d = DateTime.monday; d <= DateTime.sunday; d++)
      if ((qtd[d] ?? 0) >= amostraMinimaDiaSemana)
        DiaSemanaLiquido(d, soma[d]! / qtd[d]!, qtd[d]!),
  ]..sort((a, b) => b.liquidoMedio.compareTo(a.liquidoMedio));
  return lista;
}

AvisoCopiloto _avisoDiasSemana(List<Lancamento> dias) {
  const chave = 'copiloto.diasSemana';
  final lista = liquidoMedioPorDiaSemana(dias);
  if (lista.length < 2) return const AvisoCopiloto(chave, null);
  final melhor = lista.first;
  final pior = lista.last;
  return AvisoCopiloto(
    chave,
    'Melhor dia: ${nomesDiaSemana[melhor.diaSemana]}, líquido médio '
        'de ${brl(melhor.liquidoMedio)}. Pior: '
        '${nomesDiaSemana[pior.diaSemana]}, ${brl(pior.liquidoMedio)}.',
    'Média de ${melhor.ocorrencias} ${nomesDiaSemana[melhor.diaSemana]}s '
        'e ${pior.ocorrencias} ${nomesDiaSemana[pior.diaSemana]}s '
        'com lançamento.',
  );
}

/// Monta os três avisos do copiloto para hoje.
Copiloto calcularCopiloto(
        List<Lancamento> dias, ConfigMotorista config, String hojeIso) =>
    Copiloto(
      _avisoRitmo(dias, config, hojeIso),
      _avisoRsKm(dias, config, hojeIso),
      _avisoDiasSemana(dias),
    );
