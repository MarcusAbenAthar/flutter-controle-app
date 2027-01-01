import '../models/lancamento.dart';
import 'copiloto.dart';
import 'orcamento.dart';
import 'preferencias.dart';
import 'relatorios.dart';
import 'repository.dart';
import 'voz_parser.dart';

// v75: janelaPeriodo mora em relatorios.dart (fonte única da
// semântica de ciclo/mês/dia para voz e aba de relatórios);
// reexportada aqui para quem já importava de comandos.
export 'relatorios.dart' show janelaPeriodo;

/// Caminho de voz escolhido em runtime.
///
/// Regra do Marcus: "Se Android menor que 15 então use o botão interno,
/// senão Gemini." O recurso que permite ao Gemini controlar o app
/// (AppFunctions) só existe a partir do Android 16, então o limiar
/// efetivo é o Android 16: abaixo dele (inclusive o Android 15 do
/// Redmi 12 dele) usa o botão interno de voz; no Android 16+ com o
/// AppFunctions disponível, usa o Gemini — sem nova versão do app,
/// basta o aparelho atualizar.
enum CaminhoVoz { gemini, botaoInterno }

/// SDK mínimo do caminho Gemini: 36 = Android 16 (AppFunctions).
/// Android 15 = SDK 35 → botão interno.
const int sdkMinimoGemini = 36;

CaminhoVoz escolherCaminhoVoz({
  required int sdkInt,
  required bool appFunctionsDisponivel,
}) {
  if (sdkInt >= sdkMinimoGemini && appFunctionsDisponivel) {
    return CaminhoVoz.gemini;
  }
  return CaminhoVoz.botaoInterno;
}

/// Descrição das funções expostas para o Gemini (AppFunctions).
/// Quando o registro do AppFunctions entrar no build (biblioteca
/// androidx.appfunctions + compilador), cada item abaixo vira uma
/// função chamável pelo Gemini apontando para o método de mesmo nome
/// em [ServicoComandos] — a lógica já é a mesma da voz interna.
const funcoesGemini = <Map<String, String>>[
  {
    'nome': 'lancar_corrida',
    'descricao':
        'Lança o valor de uma corrida recém-feita no bruto do dia. '
        'Parâmetros: valor (reais), origem (Uber, 99 ou Particular).',
  },
  {
    'nome': 'fechar_dia',
    'descricao':
        'Fecha o dia registrando a quilometragem final. '
        'Parâmetro: km_final.',
  },
  {
    'nome': 'resumo_copiloto',
    'descricao':
        'Copiloto financeiro: ritmo do pagamento semanal no ciclo, '
        'R\$/km dos apps contra o ciclo anterior e melhor/pior '
        'dia da semana por líquido médio.',
  },
  {
    'nome': 'resumo_periodo',
    'descricao':
        'Consulta de histórico: quanto fez hoje, ontem, no ciclo '
        'semanal atual ou anterior, neste mês ou no mês passado. '
        'Bruto apps, particular/bônus, líquido, km e R\$/km.',
  },
  {
    'nome': 'resumo_hoje',
    'descricao': 'Resume o dia: bruto, líquido, número de corridas e km.',
  },
];

class ResultadoComando {
  /// Frase pronta para falar (TTS) ou mostrar na tela.
  final String mensagem;
  final double brutoHoje;
  final double liquidoHoje;
  final int qtdCorridasHoje;

  const ResultadoComando({
    required this.mensagem,
    required this.brutoHoje,
    required this.liquidoHoje,
    required this.qtdCorridasHoje,
  });
}

String _hojeIso() {
  final n = DateTime.now();
  return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

/// Camada única de comandos do motorista. A voz interna (botão) chama
/// estes métodos hoje; o Gemini (AppFunctions, Android 16+) chamará os
/// mesmos métodos amanhã. Nenhuma regra de negócio fica na tela.
class ServicoComandos {
  final ControleRepository repo;
  const ServicoComandos(this.repo);

  /// v79 (revisão de Imediato): contagem falada é de corridas
  /// confirmadas — cancelada/agendada/rascunho não é corrida
  /// feita, mesma regra do dinheiro e do fechamento.
  int _qtdConfirmadas(List<Corrida> corridas) =>
      corridas.where((c) => c.confirmado).length;

  Future<Lancamento?> _lancamentoHoje() async {
    final items = await repo.listarLancamentos();
    return items.where((e) => e.data == _hojeIso()).firstOrNull;
  }

  /// "Acabei de fazer mais X": soma a corrida no bruto do dia.
  Future<ResultadoComando> lancarCorrida({
    required double valor,
    String origem = '',
  }) async {
    final n = DateTime.now();
    await repo.adicionarCorrida(
      Corrida(
        data: _hojeIso(),
        hora:
            '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}',
        valor: valor,
        origem: origem,
      ),
    );
    final hoje = await _lancamentoHoje();
    final corridas = await repo.listarCorridas(_hojeIso());
    final bruto = hoje?.totalBruto ?? valor;
    final onde = origem.isEmpty ? '' : ' no $origem';
    return ResultadoComando(
      mensagem:
          'Lançado ${brl(valor)}$onde. Bruto de hoje: ${brl(bruto)} em '
          '${_qtdConfirmadas(corridas)} ${_qtdConfirmadas(corridas) == 1 ? 'corrida' : 'corridas'}.',
      brutoHoje: bruto,
      liquidoHoje: hoje?.liquido ?? bruto,
      qtdCorridasHoje: _qtdConfirmadas(corridas),
    );
  }

  /// "Fechar o dia, km final X": registra o km final e fecha o dia.
  Future<ResultadoComando> fecharDia({required double kmFinal}) async {
    final fechamento = await repo.fecharDia(_hojeIso(), kmFinal);
    final hoje = await _lancamentoHoje();
    final bruto = hoje?.totalBruto ?? fechamento?.brutoAcumulado ?? 0;
    final qtd = fechamento?.qtdCorridas ?? 0;
    return ResultadoComando(
      mensagem:
          'Dia fechado com ${numeroBr(kmFinal, casas: 1)} km. '
          'Bruto de ${brl(bruto)} em $qtd '
          '${qtd == 1 ? 'corrida' : 'corridas'}. Bom descanso!',
      brutoHoje: bruto,
      liquidoHoje: hoje?.liquido ?? bruto,
      qtdCorridasHoje: qtd,
    );
  }

  /// "Quanto eu fiz hoje?"
  Future<ResultadoComando> resumoHoje() async {
    final hoje = await _lancamentoHoje();
    final corridas = await repo.listarCorridas(_hojeIso());
    if (hoje == null || hoje.totalBruto <= 0) {
      return const ResultadoComando(
        mensagem: 'Hoje ainda não tem lançamento.',
        brutoHoje: 0,
        liquidoHoje: 0,
        qtdCorridasHoje: 0,
      );
    }
    final km = hoje.km > 0 ? ', em ${numeroBr(hoje.km, casas: 1)} km' : '';
    return ResultadoComando(
      mensagem:
          'Hoje você fez ${brl(hoje.totalBruto)} de bruto e '
          '${brl(hoje.liquido)} de líquido, em ${_qtdConfirmadas(corridas)} '
          '${_qtdConfirmadas(corridas) == 1 ? 'corrida' : 'corridas'}$km.',
      brutoHoje: hoje.totalBruto,
      liquidoHoje: hoje.liquido,
      qtdCorridasHoje: _qtdConfirmadas(corridas),
    );
  }

  /// Consulta de histórico por período (v18): "quanto eu fiz ontem?"
  /// Semana = ciclo 6+1 do usuário (terça a domingo com vencimento
  /// na segunda, no padrão). Não altera dados.
  Future<ResultadoComando> resumoPeriodo(
    PeriodoConsulta periodo, {
    MetricaConsulta metrica = MetricaConsulta.geral,
    int diaSemana = 0,
  }) async {
    final dias = await repo.listarLancamentos();
    final config = await repo.carregarConfig();
    final hoje = await _lancamentoHoje();
    final corridas = await repo.listarCorridas(_hojeIso());
    final todas = await repo.listarTodasCorridas();
    final (inicio, fim, _) = janelaPeriodo(
      periodo,
      config,
      _hojeIso(),
      diaSemana: diaSemana,
    );
    final qtdPeriodo = todas.where((c) {
      final d = DateTime.tryParse(c.data);
      return c.confirmado &&
          d != null &&
          !d.isBefore(inicio) &&
          d.isBefore(fim);
    }).length;
    return ResultadoComando(
      mensagem: resumirPeriodo(
        dias,
        config,
        periodo,
        _hojeIso(),
        metrica: metrica,
        diaSemana: diaSemana,
        qtdCorridasPeriodo: qtdPeriodo,
      ),
      brutoHoje: hoje?.totalBruto ?? 0,
      liquidoHoje: hoje?.liquido ?? 0,
      qtdCorridasHoje: _qtdConfirmadas(corridas),
    );
  }

  /// "Gastei 90 de combustível": soma na despesa do dia.
  Future<ResultadoComando> lancarDespesa({
    required double valor,
    required String categoria,
  }) async {
    final items = await repo.listarLancamentos();
    final hoje = items.where((e) => e.data == _hojeIso()).firstOrNull;
    await repo.salvarLancamento(
      Lancamento(
        data: _hojeIso(),
        bruto: hoje?.bruto ?? 0,
        km: hoje?.km ?? 0,
        combustivel:
            (hoje?.combustivel ?? 0) + (categoria == 'combustivel' ? valor : 0),
        alimentacao:
            (hoje?.alimentacao ?? 0) + (categoria == 'alimentacao' ? valor : 0),
        outros: (hoje?.outros ?? 0) + (categoria == 'outros' ? valor : 0),
        bonus: hoje?.bonus ?? 0,
        origemImportada: hoje?.origemImportada ?? '',
        kmManual: hoje?.kmManual ?? false,
      ),
    );
    final atualizado = await _lancamentoHoje();
    final corridas = await repo.listarCorridas(_hojeIso());
    final rotulo = switch (categoria) {
      'combustivel' => 'de combustível',
      'alimentacao' => 'de alimentação',
      _ => 'de despesa',
    };
    return ResultadoComando(
      mensagem:
          'Lançado ${brl(valor)} $rotulo. '
          'Líquido de hoje: ${brl(atualizado?.liquido ?? -valor)}.',
      brutoHoje: atualizado?.totalBruto ?? 0,
      liquidoHoje: atualizado?.liquido ?? -valor,
      qtdCorridasHoje: _qtdConfirmadas(corridas),
    );
  }

  /// "Corrige o último pra X": troca o valor da última corrida de
  /// hoje mantendo a origem.
  Future<ResultadoComando> corrigirUltimo(double novoValor) async {
    final corridas = await repo.listarCorridas(_hojeIso());
    if (corridas.isEmpty) {
      final hoje = await _lancamentoHoje();
      return ResultadoComando(
        mensagem: 'Não tem corrida lançada hoje pra corrigir.',
        brutoHoje: hoje?.totalBruto ?? 0,
        liquidoHoje: hoje?.liquido ?? 0,
        qtdCorridasHoje: 0,
      );
    }
    final ultima = corridas.last;
    await repo.excluirCorrida(ultima);
    await repo.adicionarCorrida(
      Corrida(
        data: ultima.data,
        hora: ultima.hora,
        valor: novoValor,
        origem: ultima.origem,
      ),
    );
    final hoje = await _lancamentoHoje();
    final restantes = await repo.listarCorridas(_hojeIso());
    return ResultadoComando(
      mensagem:
          'Corrigido: última corrida agora é ${brl(novoValor)} '
          '(era ${brl(ultima.valor)}). '
          'Bruto de hoje: ${brl(hoje?.totalBruto ?? 0)}.',
      brutoHoje: hoje?.totalBruto ?? 0,
      liquidoHoje: hoje?.liquido ?? 0,
      qtdCorridasHoje: _qtdConfirmadas(restantes),
    );
  }

  /// "Quanto falta pra meta?"
  Future<ResultadoComando> consultaMeta() async {
    final meta = await Preferencias().metaDia();
    final hoje = await _lancamentoHoje();
    final liquido = hoje?.liquido ?? 0;
    final progresso = calcularProgressoMeta(meta, liquido);
    final corridas = await repo.listarCorridas(_hojeIso());
    return ResultadoComando(
      mensagem: progresso.batida
          ? 'Meta de ${brl(meta)} batida: líquido de ${brl(liquido)} '
                '(${progresso.percentual.toStringAsFixed(0)}%).'
          : 'Faltam ${brl(progresso.falta)} pra meta de ${brl(meta)}. '
                'Líquido de hoje: ${brl(liquido)} '
                '(${progresso.percentual.toStringAsFixed(0)}%).',
      brutoHoje: hoje?.totalBruto ?? 0,
      liquidoHoje: liquido,
      qtdCorridasHoje: _qtdConfirmadas(corridas),
    );
  }

  /// "Desfaz": apaga a última corrida lançada hoje e ajusta o dia.
  Future<ResultadoComando> desfazerUltima() async {
    final corridas = await repo.listarCorridas(_hojeIso());
    if (corridas.isEmpty) {
      final hoje = await _lancamentoHoje();
      return ResultadoComando(
        mensagem: 'Não tem corrida lançada hoje pra desfazer.',
        brutoHoje: hoje?.totalBruto ?? 0,
        liquidoHoje: hoje?.liquido ?? 0,
        qtdCorridasHoje: 0,
      );
    }
    final ultima = corridas.last;
    await repo.excluirCorrida(ultima);
    final hoje = await _lancamentoHoje();
    final restantes = await repo.listarCorridas(_hojeIso());
    return ResultadoComando(
      mensagem:
          'Desfeito: corrida de ${brl(ultima.valor)} apagada. '
          'Bruto de hoje: ${brl(hoje?.totalBruto ?? 0)}.',
      brutoHoje: hoje?.totalBruto ?? 0,
      liquidoHoje: hoje?.liquido ?? 0,
      qtdCorridasHoje: _qtdConfirmadas(restantes),
    );
  }

  /// "Como tô?" — copiloto financeiro (estatística local).
  Future<ResultadoComando> resumoCopiloto() async {
    final dias = await repo.listarLancamentos();
    final config = await repo.carregarConfig();
    final copiloto = calcularCopiloto(dias, config, _hojeIso());
    final hoje = await _lancamentoHoje();
    final corridas = await repo.listarCorridas(_hojeIso());
    return ResultadoComando(
      mensagem: copiloto.resumoFalado,
      brutoHoje: hoje?.totalBruto ?? 0,
      liquidoHoje: hoje?.liquido ?? 0,
      qtdCorridasHoje: _qtdConfirmadas(corridas),
    );
  }
}

const _nomesDia = {
  DateTime.monday: 'segunda',
  DateTime.tuesday: 'terça',
  DateTime.wednesday: 'quarta',
  DateTime.thursday: 'quinta',
  DateTime.friday: 'sexta',
  DateTime.saturday: 'sábado',
  DateTime.sunday: 'domingo',
};

/// Frase de resposta da consulta de histórico, no modelo aprovado:
/// bruto apps, particular/bônus, líquido, km e R$/km só dos apps.
/// Sem lançamento no período, diz isso sem inventar número.
String resumirPeriodo(
  List<Lancamento> dias,
  ConfigMotorista config,
  PeriodoConsulta periodo,
  String hojeIso, {
  MetricaConsulta metrica = MetricaConsulta.geral,
  int diaSemana = 0,
  int qtdCorridasPeriodo = 0,
}) {
  final (inicio, fim, rotulo) = janelaPeriodo(
    periodo,
    config,
    hojeIso,
    diaSemana: diaSemana,
  );

  // v30: operacional (líquido, gastos, R$/km, média) só dia
  // completo (km lançado). Dia importado/sem km entra só como
  // faturamento histórico separado — o PDF retroativo não tem
  // km nem despesas, e somá-lo como líquido distorcia a conta.
  ({
    double apps,
    double particular,
    double gasto,
    double comb,
    double alim,
    double outras,
    double km,
    double appsComKm,
    double totalComKm,
    double faturamentoSemKm,
    int diasComLancamento,
    int diasCompletos,
    int diasSemKm,
    bool tem,
  })
  somar(DateTime ini, DateTime fimEx) {
    var apps = 0.0, part = 0.0, comb = 0.0, alim = 0.0, outras = 0.0;
    var km = 0.0, appsComKm = 0.0, totalComKm = 0.0;
    var faturamentoSemKm = 0.0;
    var qtd = 0, completos = 0, semKm = 0;
    for (final dia in dias) {
      final data = DateTime.tryParse(dia.data);
      if (data == null) continue;
      final d = DateTime(data.year, data.month, data.day);
      if (d.isBefore(ini) || !d.isBefore(fimEx)) continue;
      qtd++;
      apps += dia.bruto;
      part += dia.bonus;
      if (!dia.completo) {
        semKm++;
        faturamentoSemKm += dia.totalBruto;
        continue;
      }
      completos++;
      appsComKm += dia.bruto;
      totalComKm += dia.totalBruto;
      comb += dia.combustivel;
      alim += dia.alimentacao;
      outras += dia.outros;
      km += dia.km;
    }
    return (
      apps: apps,
      particular: part,
      gasto: comb + alim + outras,
      comb: comb,
      alim: alim,
      outras: outras,
      km: km,
      appsComKm: appsComKm,
      totalComKm: totalComKm,
      faturamentoSemKm: faturamentoSemKm,
      diasComLancamento: qtd,
      diasCompletos: completos,
      diasSemKm: semKm,
      tem: qtd > 0,
    );
  }

  final r = somar(inicio, fim);
  // Líquido operacional: só dias completos.
  final liquido = r.totalComKm - r.gasto;
  final notaSemKm = r.diasSemKm > 0
      ? ' Mais ${brl(r.faturamentoSemKm)} de faturamento '
            'importado/sem km em ${r.diasSemKm} '
            '${r.diasSemKm == 1 ? 'dia' : 'dias'}, fora do líquido '
            'porque o histórico não traz km nem despesas.'
      : '';

  switch (metrica) {
    case MetricaConsulta.pagamento:
      final eq = calcularPontoEquilibrioSemana(dias, config, hojeIso);
      final quando = eq.diasRestantes == 0
          ? 'hoje'
          : eq.diasRestantes == 1
          ? 'amanhã'
          : 'em ${eq.diasRestantes} dias';
      final falta = eq.falta > 0
          ? 'Faltam ${brl(eq.falta)} pra cobrir carro e combustível '
                'do ciclo (bruto de ${brl(eq.brutoSemana)} contra alvo '
                'de ${brl(eq.alvo)}).'
          : 'Ciclo já coberto: bruto de ${brl(eq.brutoSemana)} contra '
                'alvo de ${brl(eq.alvo)}.';
      return 'Pagamento $quando, '
          '${_nomesDia[eq.vencimento.weekday]} '
          '${eq.vencimento.day.toString().padLeft(2, '0')}/'
          '${eq.vencimento.month.toString().padLeft(2, '0')}. $falta';
    case MetricaConsulta.comparativo:
      final (iniAnt, fimAnt, _) = janelaPeriodo(
        PeriodoConsulta.cicloAnterior,
        config,
        hojeIso,
      );
      final (iniAtu, fimAtu, _) = janelaPeriodo(
        PeriodoConsulta.cicloAtual,
        config,
        hojeIso,
      );
      final ant = somar(iniAnt, fimAnt);
      final atu = somar(iniAtu, fimAtu);
      if (!ant.tem && !atu.tem) {
        return 'Sem lançamento neste ciclo nem no passado pra comparar.';
      }
      final liqAnt = ant.totalComKm - ant.gasto;
      final liqAtu = atu.totalComKm - atu.gasto;
      final dif = liqAtu - liqAnt;
      final sinal = dif >= 0 ? 'acima' : 'abaixo';
      return 'Neste ciclo: líquido de ${brl(liqAtu)} até agora. '
          'Ciclo passado: ${brl(liqAnt)}. '
          'Você está ${brl(dif.abs())} $sinal do ciclo passado.';
    case MetricaConsulta.projecao:
      final eq = calcularPontoEquilibrioSemana(dias, config, hojeIso);
      final hoje = DateTime.parse(hojeIso);
      final base = DateTime(hoje.year, hoje.month, hoje.day);
      // Dias de trabalho do ciclo já decorridos (inclui hoje se for
      // dia de trabalho; no dia do pagamento, ciclo fechado).
      var decorridos = base.difference(eq.inicioCiclo).inDays + 1;
      if (decorridos > 6) decorridos = 6;
      if (decorridos < 1) decorridos = 1;
      if (!r.tem || eq.brutoSemana <= 0) {
        return 'Sem bruto neste ciclo ainda pra projetar.';
      }
      // v30: projeção de menos de 3 dias trabalhados é base
      // fraca; mostra a falta conferível, sem fechar número.
      final ritmo = calcularRitmoPagamento(dias, config, hojeIso);
      if (ritmo != null && ritmo.baseFraca && ritmo.diasRestantes > 0) {
        return 'Base fraca pra projetar: só '
            '${ritmo.diasTrabalhados} '
            '${ritmo.diasTrabalhados == 1 ? 'dia trabalhado' : 'dias trabalhados'} '
            'neste ciclo. Faltam ${brl(eq.falta)} pra cobrir '
            'carro e combustível (bruto do ciclo contra o alvo, '
            'não saldo em conta).';
      }
      final projecao = eq.brutoSemana / decorridos * 6;
      return 'Projeção simples, se manter o ritmo: fechar o ciclo com '
          'cerca de ${brl(projecao)} de bruto, contra alvo de '
          '${brl(eq.alvo)} (carro e combustível). '
          'É projeção, não garantia.';
    case MetricaConsulta.corridas:
      return qtdCorridasPeriodo == 0
          ? '$rotulo não tem corrida registrada.'
          : '$rotulo: $qtdCorridasPeriodo '
                '${qtdCorridasPeriodo == 1 ? 'corrida registrada' : 'corridas registradas'}.';
    default:
      break;
  }

  if (!r.tem) return '$rotulo não tem lançamento registrado.';

  switch (metrica) {
    case MetricaConsulta.km:
      return r.km > 0
          ? '$rotulo: ${numeroBr(r.km, casas: 0)} km rodados.'
          : '$rotulo tem lançamento, mas sem km registrado.';
    case MetricaConsulta.rsKm:
      return r.km > 0
          ? '$rotulo: ${brl(r.appsComKm / r.km)} por km só apps, '
                '${brl(r.totalComKm / r.km)} por km com particular '
                '(${numeroBr(r.km, casas: 0)} km, só dias com km '
                'lançado).'
          : '$rotulo tem lançamento, mas sem km pra calcular o R\$/km.';
    case MetricaConsulta.gastos:
      return '$rotulo: ${brl(r.gasto)} de gastos '
          '(combustível ${brl(r.comb)}, alimentação ${brl(r.alim)}, '
          'outras ${brl(r.outras)}).';
    case MetricaConsulta.combustivel:
      return '$rotulo: ${brl(r.comb)} de combustível.';
    case MetricaConsulta.alimentacao:
      return '$rotulo: ${brl(r.alim)} de alimentação.';
    case MetricaConsulta.outras:
      return '$rotulo: ${brl(r.outras)} de outras despesas.';
    case MetricaConsulta.liquido:
      return '$rotulo: ${brl(liquido)} de líquido nos dias '
          'completos (${brl(r.totalComKm)} de ganhos menos '
          '${brl(r.gasto)} de gastos).$notaSemKm';
    case MetricaConsulta.bruto:
      return '$rotulo: ${brl(r.apps)} nos apps'
          '${r.particular > 0 ? ' e ${brl(r.particular)} de particular/bônus' : ''}, '
          'bruto total de ${brl(r.apps + r.particular)}.';
    case MetricaConsulta.mediaDia:
      if (r.diasCompletos == 0) {
        return '$rotulo só tem dia importado/sem km: sem média '
            'de líquido confiável.$notaSemKm';
      }
      final media = liquido / r.diasCompletos;
      return '$rotulo: média de ${brl(media)} de líquido por dia '
          'completo (${r.diasCompletos} '
          '${r.diasCompletos == 1 ? 'dia' : 'dias'} com km lançado).'
          '$notaSemKm';
    default:
      final partes = <String>[
        '$rotulo: ${brl(r.apps)} nos apps',
        if (r.particular > 0) '${brl(r.particular)} de particular/bônus',
        '${brl(liquido)} de líquido',
        if (r.km > 0)
          '${numeroBr(r.km, casas: 0)} km, ${brl(r.appsComKm / r.km)} por km só apps, ${brl(r.totalComKm / r.km)} com particular',
      ];
      return '${partes.join(', ')}.$notaSemKm';
  }
}
