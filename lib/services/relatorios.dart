import '../models/lancamento.dart';
import 'voz_parser.dart';

/// Agrupamento/KPIs transplantados do dashboard do controle-app web
/// (agruparPorPeriodo, calcularKpis, getComparacao).
enum PeriodoRelatorio { diario, semanal, mensal, anual }

class PeriodoResumo {
  final String chave;
  final String label;
  // v30: campos operacionais somam SÓ dia completo (km lançado).
  // Dia importado/sem km não entra em lucro, margem, custo nem
  // R$/km: o PDF retroativo não traz km nem despesas, e somá-lo
  // como dia completo distorcia tudo (margem 99,1% no vídeo do
  // Marcus). Ele aparece separado em faturamentoSemKm.
  double bruto = 0; // ganhos totais dos dias completos
  double brutoApps = 0; // só apps (Uber/99), base do R$/km
  double brutoParticular = 0; // particular/bônus dos dias completos
  double comb = 0;
  double alim = 0;
  double outros = 0;
  double km = 0; // km do dia (apps + particular + deslocamento)
  // Separação do km por origem (30/12): o km do dia mistura
  // particular e apps; R$/km dos apps divide só pelo km sem
  // o particular confirmado. Sem corrida particular com km
  // conhecido, kmApps = km (legado, declarado na tela).
  double kmApps = 0;
  double kmParticular = 0;
  double liquido = 0;
  double gasto = 0;
  int diasCompletos = 0;
  // Histórico incompleto (importado retroativo ou dia sem km):
  // faturamento real, sem km/despesas — fora das métricas.
  double faturamentoSemKm = 0;
  int diasSemKm = 0;
  double faturamentoImportado = 0;
  int diasImportados = 0;
  // v75: sem-km manual separado do importado (antes o card
  // misturava valor de um com dias do outro).
  double faturamentoSemKmManual = 0;
  int diasSemKmManual = 0;
  PeriodoResumo(this.chave, this.label);

  /// R$/km só com ganho nos apps, sobre o km sem particular.
  /// Bucket legado montado à mão (kmApps não preenchido) cai
  /// no km do período, como antes.
  double get appsKm {
    final denominador = kmApps > 0 ? kmApps : km;
    return denominador > 0 ? brutoApps / denominador : 0;
  }

  /// R$/km total do período: (apps + particular) ÷ km do dia.
  double get rsKmTotal => km > 0 ? bruto / km : 0;
  bool get ativo => bruto + liquido + gasto + km + faturamentoSemKm != 0;

  /// Bucket com dia operacional (km lançado): só ele entra em
  /// comparação/gráfico de líquido. Bucket só-sem-km é
  /// histórico, não "período com líquido zero".
  bool get ativoOperacional => diasCompletos > 0;
}

/// Km confirmado de corridas Particular do dia (regra única
/// de confirmado; pendente/reajuste não separa). É a única
/// fonte de separação por origem: o lançamento do dia guarda
/// um km só, que mistura apps e particular — era assim que
/// R$ 24,90 de apps ÷ 84,9 km do dia virava "R$ 0,29/km apps"
/// em 30/12, com 65,1 km de particular no denominador.
double kmParticularConfirmado(String data, List<Corrida> corridas) {
  var soma = 0.0;
  for (final c in corridas) {
    if (c.data == data && c.origem == 'Particular') {
      soma += c.kmConfirmado;
    }
  }
  return soma.isFinite && soma > 0 ? soma : 0;
}

/// Km efetivo do dia: o maior entre o km lançado e a soma do
/// km confirmado das corridas do dia. Corrida particular
/// manual não consolida km no lançamento; sem isto o km dela
/// sumia do relatório (30/12). Km manual de odômetro maior
/// que os cards (deslocamento vazio) continua mandando.
/// Km em corrida confirmado do dia: soma do km confirmado
/// das corridas (ida até o passageiro + viagem). NÃO é o
/// odômetro do dia: deslocamento vazio entre corridas não é
/// lido e não é inventado (print Marcus 30/12 15:06: Hoje
/// mostrava "KM 85" sem dizer que era km em corrida, contra
/// 196,4 km do dia na parcial dele).
double kmCorridasConfirmadoDoDia(String data, List<Corrida> corridas) {
  var soma = 0.0;
  for (final c in corridas) {
    if (c.data == data) soma += c.kmConfirmado;
  }
  return soma.isFinite && soma > 0 ? soma : 0;
}

double kmEfetivoDoDia(Lancamento dia, List<Corrida> corridas) {
  final somaCorridas = kmCorridasConfirmadoDoDia(dia.data, corridas);
  return somaCorridas > dia.km ? somaCorridas : dia.km;
}

/// Km do particular dentro do km efetivo do dia (teto: o
/// particular confirmado não passa do km do dia).
double kmParticularDoDia(Lancamento dia, List<Corrida> corridas) {
  final efetivo = kmEfetivoDoDia(dia, corridas);
  final particular = kmParticularConfirmado(dia.data, corridas);
  return particular > efetivo ? efetivo : particular;
}

/// Km que entra no denominador do R$/km dos apps: km do dia
/// sem o km do particular confirmado. Sem corrida particular
/// com km conhecido (bônus manual antigo), é o km do dia —
/// limitação declarada, não separação inventada.
double kmAppsDoDia(Lancamento dia, List<Corrida> corridas) {
  final apps = kmEfetivoDoDia(dia, corridas) - kmParticularDoDia(dia, corridas);
  return apps > 0 ? apps : 0;
}

/// R$/km dos apps do dia, sem o km do particular.
double appsKmDoDia(Lancamento dia, List<Corrida> corridas) {
  final kmApps = kmAppsDoDia(dia, corridas);
  return kmApps > 0 ? dia.bruto / kmApps : 0;
}

String _chaveData(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime inicioSemana(String dataIso) {
  final d = DateTime.parse(dataIso);
  final diff = d.weekday == DateTime.sunday ? -6 : 1 - d.weekday;
  return DateTime(d.year, d.month, d.day + diff);
}

const _meses = [
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];

String labelPeriodo(String chave, PeriodoRelatorio periodo) {
  final p = chave.split('-');
  switch (periodo) {
    case PeriodoRelatorio.diario:
      if (p.length != 3) return chave;
      return '${p[2]}/${p[1]}/${p[0].substring(2)}';
    case PeriodoRelatorio.semanal:
      // v75: início–fim com ano (antes "Sem. 07/12" de anos
      // diferentes era indistinguível).
      final ini = parseDataIso(chave);
      if (ini == null) return chave;
      final fim = somarDias(ini, 6);
      return '${_ddMm(ini)}–${_ddMm(fim)}/${fim.year % 100}';
    case PeriodoRelatorio.mensal:
      if (p.length != 2) return chave;
      final m = int.tryParse(p[1]) ?? 0;
      if (m < 1 || m > 12) return chave;
      return '${_meses[m - 1]}/${p[0].substring(2)}';
    case PeriodoRelatorio.anual:
      return chave;
  }
}

String _ddMm(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
String _ddMmAa(DateTime d) => '${_ddMm(d)}/${d.year % 100}';

/// Data ISO estrita yyyy-MM-dd de calendário real: inválida
/// (ex.: 2026-02-31, texto corrompido) vira null em vez de
/// quebrar a tela ou rolar para outro mês.
DateTime? parseDataIso(String iso) {
  final p = iso.split('-');
  if (p.length != 3) return null;
  final a = int.tryParse(p[0]);
  final m = int.tryParse(p[1]);
  final d = int.tryParse(p[2]);
  if (a == null || m == null || d == null) return null;
  final dt = DateTime(a, m, d);
  if (dt.year != a || dt.month != m || dt.day != d) return null;
  return dt;
}

String dataIsoDe(DateTime d) => _chaveData(d);

/// Soma dias de calendário (não Duration de 24h: imune a DST).
DateTime somarDias(DateTime d, int dias) =>
    DateTime(d.year, d.month, d.day + dias);

/// Diferença em dias de calendário entre [a] e [b] (b - a).
int diferencaDias(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

List<PeriodoResumo> agruparPorPeriodo(
  List<Lancamento> dias,
  PeriodoRelatorio periodo, {
  String mes = 'all',
  String ano = 'all',
  List<Corrida> corridas = const [],
}) {
  final agrupado = <String, PeriodoResumo>{};
  for (final dia in dias) {
    if (parseDataIso(dia.data) == null) continue;
    final String chave;
    switch (periodo) {
      case PeriodoRelatorio.diario:
        chave = dia.data;
      case PeriodoRelatorio.semanal:
        chave = _chaveData(inicioSemana(dia.data));
      case PeriodoRelatorio.mensal:
        chave = dia.data.substring(0, 7);
      case PeriodoRelatorio.anual:
        chave = dia.data.substring(0, 4);
    }
    final atual = agrupado.putIfAbsent(
      chave,
      () => PeriodoResumo(chave, labelPeriodo(chave, periodo)),
    );
    _acumularDia(atual, dia, corridas);
  }
  final ordenados = agrupado.values.toList()
    ..sort((a, b) => a.chave.compareTo(b.chave));
  if (periodo != PeriodoRelatorio.diario || ordenados.isEmpty) {
    return ordenados;
  }
  // v75: zero-fill diário com teto — histórico de anos não
  // vira centenas de barras vazias (legado; a tela usa janela).
  final primeiro = parseDataIso(ordenados.first.chave);
  final ultimoD = parseDataIso(ordenados.last.chave);
  if (primeiro == null ||
      ultimoD == null ||
      diferencaDias(primeiro, ultimoD) > 400) {
    return ordenados;
  }
  // Diário: preenche dias sem lançamento com zero (igual ao web).
  final porData = {for (final p in ordenados) p.chave: p};
  var cursor = DateTime.parse(ordenados.first.chave);
  final ultimo = DateTime.parse(ordenados.last.chave);
  final resultado = <PeriodoResumo>[];
  while (!cursor.isAfter(ultimo)) {
    final chave = _chaveData(cursor);
    final m = chave.substring(5, 7);
    final a = chave.substring(0, 4);
    if ((mes == 'all' || m == mes) && (ano == 'all' || a == ano)) {
      resultado.add(
        porData[chave] ?? PeriodoResumo(chave, labelPeriodo(chave, periodo)),
      );
    }
    cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
  }
  return resultado;
}

/// KPIs operacionais: só dias completos (km lançado). O
/// histórico sem km/importado vem nos campos próprios, para a
/// tela mostrar separado e rotulado — nunca dentro de margem,
/// custo/km, R$/km ou lucro (v30).
class Kpis {
  final double faturamento;
  final double liquido;
  final double km;
  final double gasto;
  final double brutoApps;
  final int diasCompletos;
  final double faturamentoSemKm;
  final int diasSemKm;
  final double faturamentoImportado;
  final int diasImportados;
  final double faturamentoSemKmManual;
  final int diasSemKmManual;

  /// Separação apps × particular dos dias completos (30/12):
  /// faturamento já é apps + particular; kmApps é o km do dia
  /// sem o km do particular confirmado.
  final double brutoParticular;
  final double kmApps;
  final double kmParticular;

  /// Custo configurado do período (carro + combustível por km
  /// × km do dia), quando a config do motorista é informada.
  /// Piso do custo considerado: gasto lançado zero não é
  /// custo zero — era margem 100%/custo R$ 0 em 30/12 com
  /// custo configurado de ~R$ 0,99/km.
  final double custoConfigurado;

  /// Dias corridos decorridos da janela (denominador da média
  /// por dia corrido). 0 = janela não informada (legado).
  final int diasCorridos;
  Kpis(
    this.faturamento,
    this.liquido,
    this.km,
    this.gasto,
    this.brutoApps, {
    this.diasCompletos = 0,
    this.faturamentoSemKm = 0,
    this.diasSemKm = 0,
    this.faturamentoImportado = 0,
    this.diasImportados = 0,
    this.faturamentoSemKmManual = 0,
    this.diasSemKmManual = 0,
    this.diasCorridos = 0,
    this.brutoParticular = 0,
    double? kmApps,
    this.kmParticular = 0,
    this.custoConfigurado = 0,
  }) : kmApps = kmApps ?? km;

  /// Custo que entra em margem/custo por km: o maior entre o
  /// gasto lançado e o custo configurado do período. Somar os
  /// dois contaria combustível duas vezes; usar só o lançado
  /// zerava o custo em dia sem lançamento de gasto.
  double get custoConsiderado =>
      gasto > custoConfigurado ? gasto : custoConfigurado;

  /// Margem só é definida com faturamento positivo; com zero/
  /// negativo a tela mostra "—", não 0% inventado.
  bool get margemDefinida => faturamento > 0;
  double get margem =>
      margemDefinida ? (faturamento - custoConsiderado) / faturamento * 100 : 0;

  /// Média de líquido por dia trabalhado (dia completo).
  double get mediaLiquidoDiaTrabalhado =>
      diasCompletos > 0 ? liquido / diasCompletos : 0;

  /// Média de líquido por dia corrido decorrido da janela.
  double get mediaLiquidoDiaCorrido =>
      diasCorridos > 0 ? liquido / diasCorridos : 0;

  /// R$/km só com ganho nos apps, sobre o km sem particular.
  double get eficiencia => kmApps > 0 ? brutoApps / kmApps : 0;

  /// R$/km total: (apps + particular) ÷ km do dia.
  double get rsKmTotal => km > 0 ? faturamento / km : 0;

  /// Custo considerado por km, só dias completos.
  double get custoKm => km > 0 ? custoConsiderado / km : 0;
}

Kpis calcularKpis(
  List<PeriodoResumo> periodos, {
  int diasCorridos = 0,
  ConfigMotorista? config,
}) {
  double soma(double Function(PeriodoResumo) f) =>
      periodos.fold(0.0, (a, e) => a + f(e));
  int somaInt(int Function(PeriodoResumo) f) =>
      periodos.fold(0, (a, e) => a + f(e));
  final kmTotal = soma((e) => e.km);
  return Kpis(
    soma((e) => e.bruto),
    soma((e) => e.liquido),
    kmTotal,
    soma((e) => e.comb + e.alim + e.outros),
    soma((e) => e.brutoApps),
    diasCompletos: somaInt((e) => e.diasCompletos),
    faturamentoSemKm: soma((e) => e.faturamentoSemKm),
    diasSemKm: somaInt((e) => e.diasSemKm),
    faturamentoImportado: soma((e) => e.faturamentoImportado),
    diasImportados: somaInt((e) => e.diasImportados),
    faturamentoSemKmManual: soma((e) => e.faturamentoSemKmManual),
    diasSemKmManual: somaInt((e) => e.diasSemKmManual),
    diasCorridos: diasCorridos,
    brutoParticular: soma((e) => e.brutoParticular),
    // Bucket legado sem kmApps preenchido: km do período.
    kmApps: soma((e) => e.kmApps > 0 ? e.kmApps : e.km),
    kmParticular: soma((e) => e.kmParticular),
    custoConfigurado: config == null ? 0 : config.custoTotalKm * kmTotal,
  );
}

/// Comparação legada entre os dois últimos buckets
/// operacionais. v75: bucket só-sem-km não conta como
/// anterior de líquido zero, denominador é |anterior| (antes
/// −100 → −50 virava "50% menos" tendo melhorado) e os
/// rótulos dos dois períodos aparecem. A tela usa
/// [compararJanelaEquivalente]; esta fica por compatibilidade.
String comparacaoPeriodos(List<PeriodoResumo> ativos) {
  final operacionais = ativos.where((e) => e.ativoOperacional).toList();
  if (operacionais.isEmpty) return 'Sem dados reais para comparar.';
  if (operacionais.length < 2) {
    return 'Só existe um período com dados reais no momento.';
  }
  final atualP = operacionais.last;
  final anteriorP = operacionais[operacionais.length - 2];
  final atual = atualP.liquido;
  final anterior = anteriorP.liquido;
  if (anterior <= 0) {
    final dif = atual - anterior;
    return 'Líquido ${dif >= 0 ? 'subiu' : 'caiu'} '
        'em relação a ${anteriorP.label} '
        '(anterior sem base positiva para %).';
  }
  final delta = (atual - anterior) / anterior.abs() * 100;
  final sinal = delta >= 0 ? 'mais' : 'menos';
  return 'Você lucrou ${delta.abs().toStringAsFixed(1).replaceAll('.', ',')}% '
      '$sinal que em ${anteriorP.label}.';
}

/// Progresso da meta do dia (líquido alvo configurável).
class ProgressoMeta {
  final double meta;
  final double liquido;
  const ProgressoMeta(this.meta, this.liquido);
  double get falta => meta > liquido ? meta - liquido : 0;
  double get percentual => meta > 0 ? liquido / meta * 100 : 0;
  double get fracao => meta > 0 ? (liquido / meta).clamp(0.0, 1.0) : 0;
  bool get batida => meta > 0 && liquido >= meta;
}

ProgressoMeta calcularProgressoMeta(double meta, double liquidoHoje) =>
    ProgressoMeta(meta, liquidoHoje);

/// Totais de uma semana (segunda a domingo) para o comparativo.
class TotaisSemana {
  double liquido = 0;
  double km = 0;
  double gasto = 0;
  int diasCompletos = 0;
  double get custoKm => km > 0 ? gasto / km : 0;
}

class ComparativoSemanal {
  final TotaisSemana atual;
  final TotaisSemana anterior;
  const ComparativoSemanal(this.atual, this.anterior);

  /// Variação % de [atual] sobre [anterior]; null sem base anterior.
  static double? variacao(double atual, double anterior) =>
      anterior > 0 ? (atual - anterior) / anterior * 100 : null;

  double? get variacaoLiquido => variacao(atual.liquido, anterior.liquido);
  double? get variacaoKm => variacao(atual.km, anterior.km);
  double? get variacaoCustoKm => variacao(atual.custoKm, anterior.custoKm);
}

/// Semana atual (segunda de [hojeIso] até hoje) contra a semana
/// anterior completa (segunda a domingo passados).
ComparativoSemanal calcularComparativoSemanal(
  List<Lancamento> dias,
  String hojeIso,
) {
  final segundaAtual = inicioSemana(hojeIso);
  final segundaAnterior = segundaAtual.subtract(const Duration(days: 7));
  final atual = TotaisSemana();
  final anterior = TotaisSemana();
  final hoje = parseDataIso(hojeIso);
  for (final dia in dias) {
    final d = parseDataIso(dia.data);
    if (d == null) continue;
    // v75: futuro nunca entra na semana atual.
    if (hoje != null && d.isAfter(hoje)) continue;
    final alvo = !d.isBefore(segundaAtual)
        ? atual
        : !d.isBefore(segundaAnterior)
        ? anterior
        : null;
    if (alvo == null) continue;
    // v30: dia importado/sem km fora do comparativo operacional
    // (líquido sem despesa e custo/km zerado distorciam).
    if (!dia.completo) continue;
    alvo.diasCompletos++;
    alvo.liquido += dia.liquido;
    alvo.km += dia.km;
    alvo.gasto += dia.gasto;
  }
  return ComparativoSemanal(atual, anterior);
}

/// Ponto de equilíbrio do ciclo semanal (modelo 6+1 definido pelo
/// usuário): 6 dias de trabalho e o 7º dia é o pagamento/vencimento
/// semanal do carro (`config.diaVencimentoSemana`). A janela de
/// apuração são os 6 dias anteriores ao vencimento; o dia do
/// vencimento é dia de pagar e não entra como dia de trabalho.
/// Ex.: vencimento na segunda → trabalho de terça a domingo,
/// pagamento na segunda. Bruto do ciclo contra custo do carro da
/// semana + combustível lançado nos 6 dias de trabalho.
class PontoEquilibrio {
  final double brutoSemana;
  final double custoCarro;
  final double combustivelSemana;

  /// Data do vencimento/pagamento deste ciclo.
  final DateTime vencimento;

  /// Primeiro dia de trabalho do ciclo (vencimento - 6 dias).
  final DateTime inicioCiclo;

  /// Dias até o pagamento (0 = vence hoje).
  final int diasRestantes;
  const PontoEquilibrio(
    this.brutoSemana,
    this.custoCarro,
    this.combustivelSemana,
    this.vencimento,
    this.inicioCiclo,
    this.diasRestantes,
  );
  double get alvo => custoCarro + combustivelSemana;
  double get falta => alvo > brutoSemana ? alvo - brutoSemana : 0;
  double get percentual => alvo > 0 ? brutoSemana / alvo * 100 : 0;
  double get fracao => alvo > 0 ? (brutoSemana / alvo).clamp(0.0, 1.0) : 0;
  bool get atingido => alvo > 0 && brutoSemana >= alvo;

  /// Último dia de trabalho do ciclo (véspera do vencimento).
  DateTime get fimTrabalho => vencimento.subtract(const Duration(days: 1));
}

/// Vencimento do ciclo atual: próxima ocorrência do dia de
/// vencimento a partir de hoje (hoje, se hoje for o vencimento).
DateTime proximoVencimento(String hojeIso, int diaVencimentoSemana) {
  final hoje = DateTime.parse(hojeIso);
  final base = DateTime(hoje.year, hoje.month, hoje.day);
  final delta = (diaVencimentoSemana - base.weekday) % 7;
  return base.add(Duration(days: delta));
}

PontoEquilibrio calcularPontoEquilibrioSemana(
  List<Lancamento> dias,
  ConfigMotorista config,
  String hojeIso,
) {
  final vencimento = proximoVencimento(hojeIso, config.diaVencimentoSemana);
  final inicio = vencimento.subtract(const Duration(days: 6));
  final hoje = DateTime.parse(hojeIso);
  final diasRestantes = vencimento
      .difference(DateTime(hoje.year, hoje.month, hoje.day))
      .inDays;
  var bruto = 0.0;
  var comb = 0.0;
  final hojeD = parseDataIso(hojeIso);
  for (final dia in dias) {
    final d = parseDataIso(dia.data);
    if (d == null) continue;
    // Janela de trabalho: [vencimento-6, vencimento). O dia do
    // vencimento (pagamento) e dias fora do ciclo não entram.
    // v75: futuro fora. Dia sem km continua dentro: aqui a
    // conta é cobertura do pagamento com bruto real do
    // ciclo, não métrica operacional (R$/km/margem excluem
    // sem-km; o card declara a base).
    if (d.isBefore(inicio) || !d.isBefore(vencimento)) continue;
    if (hojeD != null && d.isAfter(hojeD)) continue;
    bruto += dia.totalBruto;
    comb += dia.combustivel;
  }
  return PontoEquilibrio(
    bruto,
    config.custoCarroSemana,
    comb,
    vencimento,
    inicio,
    diasRestantes,
  );
}

/// Rendimento médio por dia da semana: ganho nos apps/km ponderado
/// (particular/bônus fora do R$/km, pelo modelo aprovado).
class RendimentoDiaSemana {
  final int diaSemana; // DateTime.monday..sunday
  final double appsKm;
  final int dias;
  const RendimentoDiaSemana(this.diaSemana, this.appsKm, this.dias);
}

List<RendimentoDiaSemana> rendimentoPorDiaSemana(
  List<Lancamento> dias, {
  String? hojeIso,
  List<Corrida> corridas = const [],
}) {
  final ganhoApps = <int, double>{};
  final km = <int, double>{};
  final qtd = <int, int>{};
  final hoje = hojeIso == null ? null : parseDataIso(hojeIso);
  for (final dia in dias) {
    final data = parseDataIso(dia.data);
    // Denominador sem o km do particular confirmado (30/12).
    final kmApps = kmAppsDoDia(dia, corridas);
    if (data == null || kmApps <= 0) continue;
    if (hoje != null && data.isAfter(hoje)) continue;
    ganhoApps[data.weekday] = (ganhoApps[data.weekday] ?? 0) + dia.bruto;
    km[data.weekday] = (km[data.weekday] ?? 0) + kmApps;
    qtd[data.weekday] = (qtd[data.weekday] ?? 0) + 1;
  }
  return [
    for (var d = DateTime.monday; d <= DateTime.sunday; d++)
      if ((km[d] ?? 0) > 0)
        RendimentoDiaSemana(d, ganhoApps[d]! / km[d]!, qtd[d]!),
  ];
}

/// Melhor dia só entre dias da semana com amostra mínima
/// (padrão 1 por compatibilidade; a tela pede 2, mesma régua
/// do copiloto). Sem ninguém na amostra, null — não coroa
/// um dia único como "o melhor".
RendimentoDiaSemana? melhorDiaSemana(
  List<Lancamento> dias, {
  String? hojeIso,
  int amostraMinima = 1,
  List<Corrida> corridas = const [],
}) {
  final lista = rendimentoPorDiaSemana(
    dias,
    hojeIso: hojeIso,
    corridas: corridas,
  ).where((r) => r.dias >= amostraMinima).toList();
  if (lista.isEmpty) return null;
  return lista.reduce((a, b) => b.appsKm > a.appsKm ? b : a);
}

// ---------------------------------------------------------------------
// v75: janelas ancoradas em hoje (auditoria de períodos 28/12).
// Antes as abas eram só granularidade de agrupamento do histórico
// inteiro: KPI diário = semanal = mensal = anual sempre. Agora aba
// = janela (hoje / ciclo 6+1 / mês corrente / ano corrente) com
// navegação anterior/próxima; agrupamento vira o gráfico DENTRO da
// janela. A semântica de ciclo/mês/dia é a MESMA da voz:
// [janelaPeriodo] mora aqui (fonte única) e comandos.dart a usa.
// ---------------------------------------------------------------------

const nomesDiaSemana = {
  DateTime.monday: 'segunda',
  DateTime.tuesday: 'terça',
  DateTime.wednesday: 'quarta',
  DateTime.thursday: 'quinta',
  DateTime.friday: 'sexta',
  DateTime.saturday: 'sábado',
  DateTime.sunday: 'domingo',
};

const _nomesDiaCurto = {
  DateTime.monday: 'seg',
  DateTime.tuesday: 'ter',
  DateTime.wednesday: 'qua',
  DateTime.thursday: 'qui',
  DateTime.friday: 'sex',
  DateTime.saturday: 'sáb',
  DateTime.sunday: 'dom',
};

const _mesesLongos = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

/// Janela [inicio, fimExclusivo) e rótulo falado de cada período
/// da voz. Semana/ciclo usa o 6+1 do usuário: 6 dias de trabalho
/// terminando na véspera do vencimento semanal configurado; o dia
/// do pagamento fica fora da apuração. (Movida de comandos.dart
/// na v75 sem mudar a semântica: uma fonte só para voz e aba.)
(DateTime, DateTime, String) janelaPeriodo(
  PeriodoConsulta periodo,
  ConfigMotorista config,
  String hojeIso, {
  int diaSemana = 0,
}) {
  final hoje = DateTime.parse(hojeIso);
  final base = DateTime(hoje.year, hoje.month, hoje.day);
  switch (periodo) {
    case PeriodoConsulta.hoje:
      return (base, somarDias(base, 1), 'Hoje');
    case PeriodoConsulta.ontem:
      final ontem = somarDias(base, -1);
      return (ontem, base, 'Ontem');
    case PeriodoConsulta.anteontem:
      final anteontem = somarDias(base, -2);
      return (anteontem, somarDias(anteontem, 1), 'Anteontem');
    case PeriodoConsulta.diaSemana:
      final alvo = diaSemana == 0 ? base.weekday : diaSemana;
      final delta = (base.weekday - alvo) % 7;
      final dia = somarDias(base, -delta);
      final rotulo = delta == 0
          ? 'Hoje, ${nomesDiaSemana[alvo]}'
          : 'Na ${nomesDiaSemana[alvo]} passada';
      return (dia, somarDias(dia, 1), rotulo);
    case PeriodoConsulta.cicloAtual:
    case PeriodoConsulta.cicloAnterior:
      final vencimento = proximoVencimento(hojeIso, config.diaVencimentoSemana);
      var inicio = somarDias(vencimento, -6);
      var fim = vencimento; // dia do pagamento fora da apuração
      if (periodo == PeriodoConsulta.cicloAnterior) {
        fim = somarDias(inicio, -1);
        inicio = somarDias(fim, -6);
      }
      final ultimo = somarDias(fim, -1);
      final rotulo = periodo == PeriodoConsulta.cicloAtual
          ? 'Neste ciclo, de ${nomesDiaSemana[inicio.weekday]} a '
                '${nomesDiaSemana[ultimo.weekday]}'
          : 'No ciclo passado, de ${nomesDiaSemana[inicio.weekday]} a '
                '${nomesDiaSemana[ultimo.weekday]}';
      return (inicio, fim, rotulo);
    case PeriodoConsulta.mesAtual:
      final inicio = DateTime(base.year, base.month, 1);
      return (inicio, DateTime(base.year, base.month + 1, 1), 'Neste mês');
    case PeriodoConsulta.mesAnterior:
      final inicio = DateTime(base.year, base.month - 1, 1);
      return (inicio, DateTime(base.year, base.month, 1), 'No mês passado');
  }
}

/// Janela de relatório ancorada em hoje, com navegação.
/// [deslocamento] 0 = janela atual, -1 = anterior, etc.
/// Futuro nunca entra na janela atual: [fimEfetivoExclusivo]
/// corta em amanhã (hoje inclusive).
class JanelaRelatorio {
  final PeriodoRelatorio tipo;
  final DateTime inicio;
  final DateTime fimExclusivo;
  final DateTime hoje;
  final int deslocamento;

  /// Semanal: dia do pagamento (vencimento), fora da apuração
  /// de trabalho. Null nas outras abas.
  final DateTime? pagamento;
  const JanelaRelatorio({
    required this.tipo,
    required this.inicio,
    required this.fimExclusivo,
    required this.hoje,
    required this.deslocamento,
    this.pagamento,
  });

  bool get atual => deslocamento == 0;
  DateTime get ultimoDia => somarDias(fimExclusivo, -1);
  int get diasTotais => diferencaDias(inicio, fimExclusivo);

  /// Fim que vale para somar dado: janela atual corta no fim
  /// de hoje; lançamento futuro fica fora.
  DateTime get fimEfetivoExclusivo {
    final amanha = somarDias(hoje, 1);
    return fimExclusivo.isBefore(amanha) ? fimExclusivo : amanha;
  }

  /// Dias corridos já decorridos da janela (0 se ela ainda
  /// não começou; total se já encerrou).
  int get diasCorridosDecorridos {
    final n = diferencaDias(inicio, fimEfetivoExclusivo);
    if (n < 0) return 0;
    return n > diasTotais ? diasTotais : n;
  }

  bool get parcial => atual && diasCorridosDecorridos < diasTotais;

  bool contemData(DateTime d) =>
      !d.isBefore(inicio) && d.isBefore(fimEfetivoExclusivo);

  String get rotuloDatas =>
      '${_ddMm(inicio)}–${_ddMm(ultimoDia)}/${ultimoDia.year}';

  String get titulo {
    switch (tipo) {
      case PeriodoRelatorio.diario:
        final nome = deslocamento == 0
            ? 'Hoje'
            : deslocamento == -1
            ? 'Ontem'
            : 'Dia';
        return '$nome — ${_ddMm(inicio)}/${inicio.year}';
      case PeriodoRelatorio.semanal:
        final pag = pagamento!;
        return 'Ciclo $rotuloDatas • pagamento '
            '${_nomesDiaCurto[pag.weekday]} ${_ddMm(pag)}';
      case PeriodoRelatorio.mensal:
        final ultimoEfetivo = somarDias(fimEfetivoExclusivo, -1);
        return '${_mesesLongos[inicio.month - 1]}/${inicio.year} '
            '(${_ddMm(inicio)}–${_ddMm(ultimoEfetivo)})';
      case PeriodoRelatorio.anual:
        final ultimoEfetivo = somarDias(fimEfetivoExclusivo, -1);
        return 'Ano ${inicio.year} '
            '(${_ddMm(inicio)}–${_ddMm(ultimoEfetivo)})';
    }
  }

  /// Estado parcial/encerrado, sempre declarado.
  String get estado {
    switch (tipo) {
      case PeriodoRelatorio.diario:
        return atual ? 'Dia em andamento' : 'Dia encerrado';
      case PeriodoRelatorio.semanal:
        if (!atual) return 'Ciclo encerrado';
        if (hoje == pagamento) {
          return 'Pagamento hoje • trabalho do ciclo encerrado ontem';
        }
        final diaCiclo = diferencaDias(inicio, hoje) + 1;
        return 'Ciclo em andamento • dia $diaCiclo de 6 de trabalho';
      case PeriodoRelatorio.mensal:
        return atual
            ? 'Mês em andamento • dia ${hoje.day} de $diasTotais'
            : 'Mês encerrado';
      case PeriodoRelatorio.anual:
        return atual
            ? 'Ano em andamento • dia $diasCorridosDecorridos '
                  'de $diasTotais'
            : 'Ano encerrado';
    }
  }
}

/// Janela da aba [tipo] ancorada em [hojeIso], deslocada
/// [deslocamento] janelas (0 atual, -1 anterior). Diário,
/// ciclo e mês reusam [janelaPeriodo] (mesma semântica da
/// voz); anual é o ano calendário corrente.
JanelaRelatorio janelaRelatorio(
  PeriodoRelatorio tipo,
  ConfigMotorista config,
  String hojeIso, {
  int deslocamento = 0,
}) {
  final hoje = parseDataIso(hojeIso) ?? DateTime.now();
  final hojeD = DateTime(hoje.year, hoje.month, hoje.day);
  switch (tipo) {
    case PeriodoRelatorio.diario:
      final ancora = somarDias(hojeD, deslocamento);
      final (ini, fim, _) = janelaPeriodo(
        PeriodoConsulta.hoje,
        config,
        dataIsoDe(ancora),
      );
      return JanelaRelatorio(
        tipo: tipo,
        inicio: ini,
        fimExclusivo: fim,
        hoje: hojeD,
        deslocamento: deslocamento,
      );
    case PeriodoRelatorio.semanal:
      // Ciclo repete a cada 7 dias: ancora dentro do ciclo alvo
      // e pede o cicloAtual da voz para aquela data.
      final ancora = somarDias(hojeD, deslocamento * 7);
      final (ini, fim, _) = janelaPeriodo(
        PeriodoConsulta.cicloAtual,
        config,
        dataIsoDe(ancora),
      );
      return JanelaRelatorio(
        tipo: tipo,
        inicio: ini,
        fimExclusivo: fim,
        hoje: hojeD,
        deslocamento: deslocamento,
        pagamento: fim,
      );
    case PeriodoRelatorio.mensal:
      final ancora = DateTime(hojeD.year, hojeD.month + deslocamento, 1);
      final (ini, fim, _) = janelaPeriodo(
        PeriodoConsulta.mesAtual,
        config,
        dataIsoDe(ancora),
      );
      return JanelaRelatorio(
        tipo: tipo,
        inicio: ini,
        fimExclusivo: fim,
        hoje: hojeD,
        deslocamento: deslocamento,
      );
    case PeriodoRelatorio.anual:
      final ano = hojeD.year + deslocamento;
      return JanelaRelatorio(
        tipo: tipo,
        inicio: DateTime(ano, 1, 1),
        fimExclusivo: DateTime(ano + 1, 1, 1),
        hoje: hojeD,
        deslocamento: deslocamento,
      );
  }
}

void _acumularDia(
  PeriodoResumo atual,
  Lancamento dia, [
  List<Corrida> corridas = const [],
]) {
  // Dia completo é dia com km conhecido: lançado ou provado
  // pelas corridas confirmadas (particular manual não
  // consolida km no lançamento; o km dela não some — 30/12).
  final kmDia = kmEfetivoDoDia(dia, corridas);
  if (kmDia <= 0) {
    // v30: sem km não é dia operacional. Faturamento fica
    // visível separado, rotulado, fora de lucro/margem/custo.
    atual.faturamentoSemKm += dia.totalBruto;
    atual.diasSemKm++;
    if (dia.importado) {
      atual.faturamentoImportado += dia.totalBruto;
      atual.diasImportados++;
    } else {
      atual.faturamentoSemKmManual += dia.totalBruto;
      atual.diasSemKmManual++;
    }
    return;
  }
  atual.diasCompletos++;
  // Bruto do relatório = apps + particular, sempre.
  atual.bruto += dia.totalBruto;
  atual.brutoApps += dia.bruto;
  atual.brutoParticular += dia.bonus;
  atual.comb += dia.combustivel;
  atual.alim += dia.alimentacao;
  atual.outros += dia.outros;
  atual.km += kmDia;
  atual.kmParticular += kmParticularDoDia(dia, corridas);
  atual.kmApps += kmAppsDoDia(dia, corridas);
  atual.liquido += dia.liquido;
  atual.gasto += dia.gasto;
}

/// Buckets do gráfico DENTRO da janela, com zero nos vazios:
/// diário = o dia; semanal = 6 dias do ciclo; mensal = dias
/// do mês até hoje (mês passado: mês inteiro); anual = meses
/// até o corrente (ano passado: 12). Futuro fora sempre.
/// [fimEfetivoExclusivo] permite truncar (comparação
/// equivalente) sem mudar a janela.
List<PeriodoResumo> agruparNaJanela(
  List<Lancamento> dias,
  JanelaRelatorio janela, {
  DateTime? fimEfetivoExclusivo,
  List<Corrida> corridas = const [],
}) {
  final fim = fimEfetivoExclusivo ?? janela.fimEfetivoExclusivo;
  final buckets = <String, PeriodoResumo>{};
  final ordem = <String>[];
  void bucket(String chave, String label) {
    if (!buckets.containsKey(chave)) {
      buckets[chave] = PeriodoResumo(chave, label);
      ordem.add(chave);
    }
  }

  switch (janela.tipo) {
    case PeriodoRelatorio.diario:
    case PeriodoRelatorio.semanal:
    case PeriodoRelatorio.mensal:
      var cursor = janela.inicio;
      while (cursor.isBefore(fim)) {
        bucket(dataIsoDe(cursor), _ddMm(cursor));
        cursor = somarDias(cursor, 1);
      }
    case PeriodoRelatorio.anual:
      var cursor = janela.inicio;
      while (cursor.isBefore(fim)) {
        bucket(
          '${cursor.year}-${cursor.month.toString().padLeft(2, '0')}',
          '${_meses[cursor.month - 1]}/${cursor.year % 100}',
        );
        cursor = DateTime(cursor.year, cursor.month + 1, 1);
      }
  }

  for (final dia in dias) {
    final d = parseDataIso(dia.data);
    if (d == null || d.isBefore(janela.inicio) || !d.isBefore(fim)) {
      continue;
    }
    final chave = janela.tipo == PeriodoRelatorio.anual
        ? dia.data.substring(0, 7)
        : dia.data;
    final alvo = buckets[chave];
    if (alvo != null) _acumularDia(alvo, dia, corridas);
  }
  return [for (final c in ordem) buckets[c]!];
}

/// KPIs da janela (só dias completos nas métricas; sem-km
/// separado), com dias corridos decorridos para as médias.
/// [corridas] separa o km do particular; [config] dá o piso
/// de custo configurado (margem/custo não zeram sem gasto
/// lançado).
Kpis kpisDaJanela(
  List<Lancamento> dias,
  JanelaRelatorio janela, {
  List<Corrida> corridas = const [],
  ConfigMotorista? config,
}) => calcularKpis(
  agruparNaJanela(dias, janela, corridas: corridas),
  diasCorridos: janela.diasCorridosDecorridos,
  config: config,
);

/// Comparação equivalente: janela atual até hoje × janela
/// anterior truncada nos MESMOS dias decorridos (mês até dia
/// 28 × mês passado até dia 28; ciclo dia 4 × ciclo passado
/// dia 4), sempre com datas dos dois lados. Anterior sem
/// base positiva: diferença em R$, sem % inventada.
class ComparacaoEquivalente {
  final JanelaRelatorio atual;
  final JanelaRelatorio anterior;
  final DateTime anteriorFimEquivalente;
  final Kpis kpisAtual;
  final Kpis kpisAnterior;

  /// Só no diário: mesmo dia da semana passada.
  final Kpis? kpisMesmoDiaSemanaPassada;
  const ComparacaoEquivalente({
    required this.atual,
    required this.anterior,
    required this.anteriorFimEquivalente,
    required this.kpisAtual,
    required this.kpisAnterior,
    this.kpisMesmoDiaSemanaPassada,
  });

  double get diferencaLiquido => kpisAtual.liquido - kpisAnterior.liquido;

  /// % sobre |anterior|; null sem base positiva.
  double? get variacaoPct => kpisAnterior.liquido > 0
      ? diferencaLiquido / kpisAnterior.liquido.abs() * 100
      : null;

  String get rotuloAnteriorEquivalente {
    final ultimo = somarDias(anteriorFimEquivalente, -1);
    return '${_ddMm(anterior.inicio)}–${_ddMm(ultimo)}/${ultimo.year}';
  }

  String texto(String Function(double) fmt) {
    if (kpisAnterior.diasCompletos == 0) {
      return 'Sem dia completo no período anterior equivalente '
          '($rotuloAnteriorEquivalente) para comparar.';
    }
    final dif = diferencaLiquido;
    final pct = variacaoPct;
    final base =
        'Líquido ${fmt(kpisAtual.liquido)} '
        '(${atual.titulo}) × ${fmt(kpisAnterior.liquido)} '
        '($rotuloAnteriorEquivalente): '
        '${fmt(dif.abs())} ${dif >= 0 ? 'a mais' : 'a menos'}';
    return pct == null
        ? '$base (anterior sem base positiva para %).'
        : '$base (${pct.abs().toStringAsFixed(1).replaceAll('.', ',')}% '
              '${pct >= 0 ? 'a mais' : 'a menos'}).';
  }
}

ComparacaoEquivalente compararJanelaEquivalente(
  List<Lancamento> dias,
  ConfigMotorista config,
  PeriodoRelatorio tipo,
  String hojeIso, {
  int deslocamento = 0,
  List<Corrida> corridas = const [],
}) {
  final atual = janelaRelatorio(
    tipo,
    config,
    hojeIso,
    deslocamento: deslocamento,
  );
  final anterior = janelaRelatorio(
    tipo,
    config,
    hojeIso,
    deslocamento: deslocamento - 1,
  );
  final decorridos = atual.diasCorridosDecorridos;
  var fimEquivalente = somarDias(anterior.inicio, decorridos);
  if (fimEquivalente.isAfter(anterior.fimExclusivo)) {
    fimEquivalente = anterior.fimExclusivo;
  }
  final kAtual = kpisDaJanela(dias, atual, corridas: corridas, config: config);
  final kAnterior = calcularKpis(
    agruparNaJanela(
      dias,
      anterior,
      fimEfetivoExclusivo: fimEquivalente,
      corridas: corridas,
    ),
    diasCorridos: diferencaDias(anterior.inicio, fimEquivalente),
    config: config,
  );
  Kpis? mesmoDia;
  if (tipo == PeriodoRelatorio.diario) {
    final semanaPassada = JanelaRelatorio(
      tipo: tipo,
      inicio: somarDias(atual.inicio, -7),
      fimExclusivo: somarDias(atual.fimExclusivo, -7),
      hoje: atual.hoje,
      deslocamento: deslocamento - 7,
    );
    mesmoDia = kpisDaJanela(
      dias,
      semanaPassada,
      corridas: corridas,
      config: config,
    );
  }
  return ComparacaoEquivalente(
    atual: atual,
    anterior: anterior,
    anteriorFimEquivalente: fimEquivalente,
    kpisAtual: kAtual,
    kpisAnterior: kAnterior,
    kpisMesmoDiaSemanaPassada: mesmoDia,
  );
}

/// Reconciliação das fontes de total na janela: lançamento do
/// dia (não-importado) × corridas confirmadas (regra única).
/// Divergência pode ser lançamento manual/edição do dia ou
/// consolidação — a tela avisa em vez de deixar relatório,
/// mapa e CSV contarem histórias diferentes em silêncio.
class ReconciliacaoFontes {
  final double totalLancamentos;
  final double totalCorridasConfirmadas;
  final int corridasConfirmadas;
  final int pendentes;
  final double valorPendente;
  final int canceladasComTaxa;
  final double taxaCanceladaFora;
  final double kmLancamentos;
  final double kmCorridasConfirmadas;
  const ReconciliacaoFontes({
    required this.totalLancamentos,
    required this.totalCorridasConfirmadas,
    required this.corridasConfirmadas,
    required this.pendentes,
    required this.valorPendente,
    required this.canceladasComTaxa,
    required this.taxaCanceladaFora,
    required this.kmLancamentos,
    required this.kmCorridasConfirmadas,
  });

  double get diferenca => totalLancamentos - totalCorridasConfirmadas;

  /// Só avisa quando há corrida na janela para reconciliar;
  /// motorista só-manual não recebe alarme falso.
  bool get diverge =>
      (corridasConfirmadas > 0 || pendentes > 0) && diferenca.abs() > 0.01;
}

ReconciliacaoFontes reconciliarFontes(
  List<Lancamento> dias,
  List<Corrida> corridas,
  JanelaRelatorio janela,
) {
  var totalLanc = 0.0;
  var kmLanc = 0.0;
  for (final dia in dias) {
    final d = parseDataIso(dia.data);
    if (d == null || !janela.contemData(d) || dia.importado) continue;
    totalLanc += dia.totalBruto;
    if (dia.completo) kmLanc += dia.km;
  }
  var totalConf = 0.0;
  var kmConf = 0.0;
  var qtdConf = 0;
  var pendentes = 0;
  var valorPend = 0.0;
  var cancTaxa = 0;
  var taxaFora = 0.0;
  for (final c in corridas) {
    final d = parseDataIso(c.data);
    if (d == null || !janela.contemData(d)) continue;
    if (c.confirmado) {
      qtdConf++;
      totalConf += c.valorConfirmado;
      kmConf += c.kmConfirmado;
    } else if (c.cancelada) {
      if (c.valor > 0) {
        cancTaxa++;
        taxaFora += c.valor;
      }
    } else if (!c.agendada) {
      pendentes++;
      if (c.valor > 0) valorPend += c.valor;
    }
  }
  return ReconciliacaoFontes(
    totalLancamentos: totalLanc,
    totalCorridasConfirmadas: totalConf,
    corridasConfirmadas: qtdConf,
    pendentes: pendentes,
    valorPendente: valorPend,
    canceladasComTaxa: cancTaxa,
    taxaCanceladaFora: taxaFora,
    kmLancamentos: kmLanc,
    kmCorridasConfirmadas: kmConf,
  );
}

/// Histórico curto/velho/futuro declarado (não fingir janela
/// cheia com 3 dias de dado, nem atual com dado de 2 meses).
class ResumoHistorico {
  final DateTime? primeiro;
  final DateTime? ultimo;
  final int diasComLancamento;
  final int diasDesdeUltimo;
  final int lancamentosFuturos;
  const ResumoHistorico({
    required this.primeiro,
    required this.ultimo,
    required this.diasComLancamento,
    required this.diasDesdeUltimo,
    required this.lancamentosFuturos,
  });

  String? aviso(JanelaRelatorio janela) {
    final partes = <String>[];
    if (primeiro != null && janela.atual) {
      final diasHistorico = diferencaDias(primeiro!, janela.hoje) + 1;
      if (primeiro!.isAfter(janela.inicio)) {
        partes.add(
          'Histórico desde ${_ddMmAa(primeiro!)} '
          '($diasHistorico ${diasHistorico == 1 ? 'dia' : 'dias'}) — '
          'a janela ainda cobre só parte do período.',
        );
      }
    }
    if (ultimo != null && diasDesdeUltimo >= 2) {
      partes.add(
        'Último lançamento há $diasDesdeUltimo dias '
        '(${_ddMmAa(ultimo!)}).',
      );
    }
    if (lancamentosFuturos > 0) {
      partes.add(
        '$lancamentosFuturos lançamento(s) com data futura fora '
        'das janelas atuais.',
      );
    }
    return partes.isEmpty ? null : partes.join(' ');
  }
}

ResumoHistorico resumirHistorico(List<Lancamento> dias, String hojeIso) {
  final hoje = parseDataIso(hojeIso);
  DateTime? primeiro;
  DateTime? ultimo;
  var futuros = 0;
  var qtd = 0;
  for (final dia in dias) {
    final d = parseDataIso(dia.data);
    if (d == null) continue;
    qtd++;
    if (primeiro == null || d.isBefore(primeiro)) primeiro = d;
    if (hoje != null && d.isAfter(hoje)) {
      futuros++;
    } else if (ultimo == null || d.isAfter(ultimo)) {
      ultimo = d;
    }
  }
  return ResumoHistorico(
    primeiro: primeiro,
    ultimo: ultimo,
    diasComLancamento: qtd,
    diasDesdeUltimo: (hoje != null && ultimo != null)
        ? diferencaDias(ultimo, hoje)
        : 0,
    lancamentosFuturos: futuros,
  );
}
