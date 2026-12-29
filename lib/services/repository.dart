import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/lancamento.dart';
import 'remocao_retroativo.dart';

/// Calcula o lançamento diário resultante da substituição/inclusão de
/// uma corrida automática. Função pura para testar a contabilidade sem
/// depender do MethodChannel ou do armazenamento Android.
Lancamento calcularLancamentoAposCorridaAutomatica({
  required Lancamento? atual,
  required Corrida? anterior,
  required Corrida nova,
  required double kmAutomaticoAntes,
  required double kmAutomaticoDepois,
}) {
  final kmAtual = atual?.km ?? 0;
  // v79: km manual nunca é revertido pela soma automática.
  final kmSegueAutomatico =
      !(atual?.kmManual ?? false) && kmAtual <= kmAutomaticoAntes + 0.01;
  final anteriorParticular = anterior?.origem == 'Particular';
  final novaParticular = nova.origem == 'Particular';
  final brutoDelta =
      (novaParticular ? 0 : nova.valorConfirmado) -
      (anterior == null || anteriorParticular ? 0 : anterior.valorConfirmado);
  final bonusDelta =
      (novaParticular ? nova.valorConfirmado : 0) -
      (anterior != null && anteriorParticular ? anterior.valorConfirmado : 0);
  return Lancamento(
    data: nova.data,
    bruto: (atual?.bruto ?? 0) + brutoDelta,
    km: kmSegueAutomatico ? kmAutomaticoDepois : kmAtual,
    combustivel: atual?.combustivel ?? 0,
    alimentacao: atual?.alimentacao ?? 0,
    outros: atual?.outros ?? 0,
    bonus: (atual?.bonus ?? 0) + bonusDelta,
    origemImportada: atual?.origemImportada ?? '',
    kmManual: atual?.kmManual ?? false,
  );
}

/// v75 (frente C, mínimo em repository — coordenador
/// reconcilia com a frente B): migração da regra de
/// confirmado. Até a v74 rascunho/pendente-valor/
/// em-andamento com valor consolidava no bruto/bônus do dia;
/// na v75 só `fechada` sem conferir confirma. Sem este
/// ajuste, o valor legado ficaria no parcial/meta e
/// confirmar a corrida somaria de novo (dupla contagem).
/// Subtrai de cada dia o que a regra antiga consolidou e a
/// nova não confirma, separando apps de Particular. Km não
/// é mexido: km do dia pode ser manual (fechamento) e não dá
/// para distinguir do automático legado sem marcador —
/// divergência de km aparece na reconciliação de Relatórios.
/// Idempotente só via flag persistida (quem chama garante
/// uma vez); backup antigo restaurado depois pode
/// reintroduzir e a reconciliação avisa.
List<Lancamento> ajustarLancamentosRegraConfirmadoV75(
  List<Lancamento> lancamentos,
  List<Corrida> corridas,
) {
  bool consolidavaNaRegraAntiga(Corrida c) =>
      !c.agendada &&
      !c.agendadaVencida &&
      !c.cancelada &&
      !c.reajusteAConfirmar &&
      !c.valorLidoDaTela &&
      c.valor.isFinite;
  final tirarApps = <String, double>{};
  final tirarParticular = <String, double>{};
  for (final c in corridas) {
    if (c.confirmado || !consolidavaNaRegraAntiga(c)) continue;
    final mapa = c.origem == 'Particular' ? tirarParticular : tirarApps;
    mapa[c.data] = (mapa[c.data] ?? 0) + c.valor;
  }
  if (tirarApps.isEmpty && tirarParticular.isEmpty) return lancamentos;
  return [
    for (final l in lancamentos)
      if (tirarApps.containsKey(l.data) || tirarParticular.containsKey(l.data))
        l.copyWith(
          bruto: l.bruto - (tirarApps[l.data] ?? 0),
          bonus: l.bonus - (tirarParticular[l.data] ?? 0),
        )
      else
        l,
  ];
}

/// v75: cópia da corrida com identidade explícita. Corrida
/// manual antiga nasceu sem `id` (só chaveDedupe derivada de
/// data/hora/valor/origem); editar na aba Corridas chamava
/// registrarCorridaAutomatica, que casa por id/sessaoId — sem
/// id não casava, inseria cópia e somava o valor de novo no
/// bruto. A identidade da manual é a própria chaveDedupe
/// original: determinística, igual ao id do documento remoto
/// que o espelho já usava pra registro sem id, então editar/
/// excluir/desfazer miram o mesmo documento.
Corrida corridaComId(Corrida c, String id) => Corrida(
  data: c.data,
  hora: c.hora,
  valor: c.valor,
  origem: c.origem,
  categoria: c.categoria,
  id: id,
  automatica: c.automatica,
  importada: c.importada,
  status: c.status,
  sessaoId: c.sessaoId,
  kmIda: c.kmIda,
  kmDestino: c.kmDestino,
  tempoMin: c.tempoMin,
  paradas: c.paradas,
  bairroEmbarque: c.bairroEmbarque,
  cidadeEmbarque: c.cidadeEmbarque,
  ufEmbarque: c.ufEmbarque,
  bairroDestino: c.bairroDestino,
  cidadeDestino: c.cidadeDestino,
  ufDestino: c.ufDestino,
  inicioMs: c.inicioMs,
  fimMs: c.fimMs,
  atualizadaMs: c.atualizadaMs,
  valorDoCard: c.valorDoCard,
  tempoEstimadoMin: c.tempoEstimadoMin,
  tempoIdaMin: c.tempoIdaMin,
  reajusteAConfirmar: c.reajusteAConfirmar,
  valorLidoDaTela: c.valorLidoDaTela,
);

/// Visao consistente das colecoes locais em um unico ponto da fila.
class SnapshotControle {
  final List<Lancamento> lancamentos;
  final List<Corrida> corridas;
  final List<FechamentoDia> fechamentos;
  final List<ResumoMensalImportado> resumosImportados;
  final List<RegistroImportacao> registrosImportacao;
  final ConfigMotorista config;

  const SnapshotControle({
    required this.lancamentos,
    required this.corridas,
    required this.fechamentos,
    required this.resumosImportados,
    required this.registrosImportacao,
    required this.config,
  });
}

/// Camada de dados separada para plugar o Supabase depois.
/// Hoje: armazenamento local via canal nativo (SharedPreferences do Android).
/// Amanhã: implementar a mesma interface com Supabase (login + nuvem).
abstract class ControleRepository {
  Future<List<Lancamento>> listarLancamentos();
  Future<void> salvarLancamento(Lancamento l);

  /// Insere apenas se o dia ainda nao existe; usado por restauracoes mescladas.
  Future<bool> salvarLancamentoSeAusente(Lancamento l);
  Future<void> excluirLancamento(String data);
  Future<ConfigMotorista> carregarConfig();
  Future<void> salvarConfig(ConfigMotorista c);

  /// Captura todas as colecoes e configuracao sem intercalar mutacoes.
  Future<SnapshotControle> obterSnapshot() async => SnapshotControle(
    lancamentos: await listarLancamentos(),
    corridas: await listarTodasCorridas(),
    fechamentos: await listarFechamentos(),
    resumosImportados: await listarResumosImportados(),
    registrosImportacao: await listarRegistrosImportacao(),
    config: await carregarConfig(),
  );

  // Fluxo de voz: corridas acumulando no dia + fechamento com km final.
  // Backend futuro: Firebase/Firestore (ver README). A interface já está
  // desenhada para isso: coleções `corridas`, `fechamentos`, `lancamentos`.
  Future<List<Corrida>> listarCorridas(String data);

  /// Todas as corridas (backup e lista de registros automáticos).
  Future<List<Corrida>> listarTodasCorridas();
  Future<void> adicionarCorrida(Corrida c);

  /// Insere ou atualiza uma corrida automática (por `id`/`sessaoId`),
  /// ajustando o bruto do dia só pela diferença de valor — é assim
  /// que o rascunho vira valor final sem dupla contagem. O km do
  /// lançamento acompanha a soma automática enquanto o motorista não
  /// lançar um km manual maior (fechamento do dia sempre vence).
  Future<void> registrarCorridaAutomatica(Corrida c);

  /// Exclui uma corrida (manual ou automática) e tira o valor do
  /// bruto do dia. Usado para corrigir registro duplicado/errado.
  Future<void> excluirCorrida(Corrida c);

  /// Grava um fechamento importado de backup sem mexer no lançamento.
  Future<void> restaurarFechamento(FechamentoDia f);

  /// Insere fechamento apenas quando a data ainda nao possui um.
  Future<bool> restaurarFechamentoSeAusente(FechamentoDia f);

  /// Insere uma corrida importada/restaurada sem somar no bruto do
  /// dia (o bruto já veio fechado no backup/nuvem).
  Future<void> restaurarCorrida(Corrida c);

  /// Insere corrida restaurada somente se sua identidade ainda nao existe.
  Future<bool> restaurarCorridaSeAusente(Corrida c);
  Future<FechamentoDia?> fecharDia(String data, double kmFinal);
  Future<List<FechamentoDia>> listarFechamentos();

  /// Apaga lançamentos, corridas e fechamentos (dados de teste/começar
  /// do zero). Mantém as configurações do motorista. Na nuvem, espelha
  /// a limpeza quando sincronizado.
  Future<void> limparTodosDados();

  // v31: importador de histórico removido. Listar continua só
  // para a remoção do retroativo contar/limpar o que restar;
  // não há mais caminho para gravar resumo/registro importado.
  Future<List<ResumoMensalImportado>> listarResumosImportados() async =>
      const [];
  Future<List<RegistroImportacao>> listarRegistrosImportacao() async =>
      const [];

  /// v30: apaga tudo que veio da importação retroativa v29
  /// (decisão do Marcus: retroativo fora do app), preservando
  /// manual/voz/leitor e configurações.
  Future<ResultadoRemocaoRetroativo> removerRetroativoImportado() async =>
      const ResultadoRemocaoRetroativo();

  /// v30: tenta espelhar a remoção na nuvem de novo (quando a
  /// primeira tentativa ficou sem rede/login). True = nuvem
  /// limpa ou nada a fazer.
  Future<bool> sincronizarRemocaoRetroativo() async => true;
}

class LocalRepository implements ControleRepository {
  static const _channel = MethodChannel('br.com.marcusaben.controle/storage');
  static const _kLancamentos = 'lancamentos_v1';
  static const _kConfig = 'config_motorista_v1';
  static const _kCorridas = 'corridas_v1';
  static const _kFechamentos = 'fechamentos_v1';
  static const _kResumosImportados = 'resumos_importados_v1';
  static const _kRegistrosImportacao = 'registros_importacao_v1';
  static const _kMigracaoConfirmadoV75 = 'migracao_confirmado_v75';
  static const _kMigracaoKmManualV79 = 'migracao_km_manual_v79';

  Future<String?> _get(String key) =>
      _channel.invokeMethod<String>('get', {'key': key});
  Future<void> _set(String key, String value) =>
      _channel.invokeMethod('set', {'key': key, 'value': value});

  /// Grava chaves relacionadas na mesma transacao SharedPreferences.
  /// Usado quando dois documentos precisam permanecer consistentes
  /// (corridas + resumo financeiro diario).
  Future<void> _setMany(Map<String, String> values) =>
      _channel.invokeMethod('setMany', {'values': values});

  @override
  Future<SnapshotControle> obterSnapshot() => _serializar(
    () async => SnapshotControle(
      lancamentos: await _listarLancamentosInterno(),
      corridas: await _todasCorridas(),
      fechamentos: await _listarFechamentosInterno(),
      resumosImportados: await _listarResumosImportadosInterno(),
      registrosImportacao: await _listarRegistrosImportacaoInterno(),
      config: await _carregarConfigInterno(),
    ),
  );

  /// Indica se há dados operacionais (lançamentos, corridas ou
  /// fechamentos) cuja propriedade precisa estar comprovada antes
  /// de migrar/espelhar (A-02). Configuração sozinha NÃO conta:
  /// quem só ajustou custos/tema antes do primeiro login não tem
  /// dado financeiro a proteger, e tratá-la como dado local
  /// bloqueava a restauração para sempre (legado sem dono sem
  /// caminho de saída). Config sem prova nunca é migrada para
  /// cima de uma conta: na restauração, a config da nuvem vence
  /// quando existe; sem config na nuvem, a local é preservada.
  Future<bool> temDadosParaMigracao() => _serializar(() async {
    final lancamentos = await _listarLancamentosInterno();
    final corridas = await _todasCorridas();
    final fechamentos = await _listarFechamentosInterno();
    return lancamentos.isNotEmpty ||
        corridas.isNotEmpty ||
        fechamentos.isNotEmpty;
  });

  /// Distingue configuração realmente persistida dos defaults retornados
  /// por carregarConfig() quando ainda não existe chave local.
  Future<bool> temConfigSalva() => _serializar(() async {
    final config = await _get(_kConfig);
    return config != null && config.isNotEmpty;
  });

  /// Substitui o snapshot local baixado da nuvem em uma única gravação.
  /// Evita deixar só lançamentos ou só corridas locais se a restauração
  /// for interrompida no meio do download.
  Future<bool> restaurarSnapshotSeVazio({
    required List<Lancamento> lancamentos,
    required List<Corrida> corridas,
    required List<FechamentoDia> fechamentos,
    ConfigMotorista? config,
  }) => _serializar(() async {
    // Verificação e substituição ficam na mesma fila que as
    // gravações da interface. Uma corrida lançada durante o
    // download impede a restauração de sobrescrever o usuário.
    final lancamentosLocais = await _listarLancamentosInterno();
    final corridasLocais = await _todasCorridas();
    final fechamentosLocais = await _listarFechamentosInterno();
    // Configuração local sozinha não bloqueia (A-02): ela não é
    // dado financeiro nem prova de propriedade. Se a nuvem tem
    // config, ela vence abaixo (a local sem dono não migra para
    // cima da conta); se a nuvem não tem, a chave local fica
    // intacta e a preferência do aparelho é preservada.
    if (lancamentosLocais.isNotEmpty ||
        corridasLocais.isNotEmpty ||
        fechamentosLocais.isNotEmpty) {
      return false;
    }
    // Snapshot da nuvem pode vir da regra antiga (v75):
    // ajusta antes de gravar e marca a migração feita.
    final lancamentosAjustados = ajustarLancamentosRegraConfirmadoV75(
      lancamentos,
      corridas,
    );
    _migracaoConfirmadoVerificada = true;
    await _setMany({
      _kLancamentos: jsonEncode(
        lancamentosAjustados.map((e) => e.toJson()).toList(),
      ),
      _kMigracaoConfirmadoV75: '1',
      _kCorridas: jsonEncode(corridas.map((e) => e.toJson()).toList()),
      _kFechamentos: jsonEncode(fechamentos.map((e) => e.toJson()).toList()),
      if (config != null) _kConfig: jsonEncode(config.toJson()),
    });
    return true;
  });

  /// v72 (análise 27/12, item 3): escritas serializadas. Toda
  /// mutação lê-altera-regrava lista inteira; duas ao mesmo
  /// tempo se sobrescreviam. Agora entram numa fila única, na
  /// ordem de chamada. Chamadas internas usam os métodos
  /// *Interno (sem trava) pra não travar em aninhamento.
  Future<void> _cadeiaEscritas = Future.value();

  Future<T> _serializar<T>(Future<T> Function() operacao) {
    final resultado = _cadeiaEscritas.then((_) => operacao());
    _cadeiaEscritas = resultado.then((_) {}, onError: (_) {});
    return resultado;
  }

  @override
  Future<List<Lancamento>> listarLancamentos() =>
      _serializar(_listarLancamentosInterno);

  bool _migracaoConfirmadoVerificada = false;

  /// Roda a migração v75 uma vez (flag persistida), dentro da
  /// fila serializada de quem chamou. Leitura crua das chaves
  /// para não recursar nos listadores.
  Future<void> _garantirMigracaoConfirmadoV75() async {
    if (_migracaoConfirmadoVerificada) return;
    _migracaoConfirmadoVerificada = true;
    final flag = await _get(_kMigracaoConfirmadoV75);
    if (flag != null && flag.isNotEmpty) return;
    final rawLanc = await _get(_kLancamentos);
    final rawCorridas = await _get(_kCorridas);
    final lancamentos = (rawLanc == null || rawLanc.isEmpty)
        ? <Lancamento>[]
        : (jsonDecode(rawLanc) as List<dynamic>)
              .map((e) => Lancamento.fromJson(e as Map<String, dynamic>))
              .toList();
    final corridas = (rawCorridas == null || rawCorridas.isEmpty)
        ? <Corrida>[]
        : (jsonDecode(rawCorridas) as List<dynamic>)
              .map((e) => Corrida.fromJson(e as Map<String, dynamic>))
              .toList();
    final ajustados = ajustarLancamentosRegraConfirmadoV75(
      lancamentos,
      corridas,
    );
    if (identical(ajustados, lancamentos)) {
      // Nada a ajustar: só a flag, sem reescrever lançamentos
      // (leitura não vira escrita em massa).
      await _set(_kMigracaoConfirmadoV75, '1');
      return;
    }
    await _setMany({
      _kLancamentos: jsonEncode(ajustados.map((e) => e.toJson()).toList()),
      _kMigracaoConfirmadoV75: '1',
    });
  }

  bool _migracaoKmManualVerificada = false;

  /// v79: dia com fechamento gravado tem km do odômetro —
  /// nasce kmManual na migração, pra soma automática nunca
  /// reverter o km final em silêncio. Uma vez, flag persistida.
  Future<void> _garantirMigracaoKmManualV79() async {
    if (_migracaoKmManualVerificada) return;
    _migracaoKmManualVerificada = true;
    final flag = await _get(_kMigracaoKmManualV79);
    if (flag != null && flag.isNotEmpty) return;
    final rawLanc = await _get(_kLancamentos);
    final rawFech = await _get(_kFechamentos);
    if (rawLanc == null ||
        rawLanc.isEmpty ||
        rawFech == null ||
        rawFech.isEmpty) {
      await _set(_kMigracaoKmManualV79, '1');
      return;
    }
    final datasFechadas = (jsonDecode(rawFech) as List<dynamic>)
        .map((e) => (e as Map)['data'] as String?)
        .whereType<String>()
        .toSet();
    final lancamentos = (jsonDecode(rawLanc) as List<dynamic>)
        .map((e) => Lancamento.fromJson(e as Map<String, dynamic>))
        .toList();
    var mudou = false;
    final ajustados = [
      for (final l in lancamentos)
        if (!l.kmManual && datasFechadas.contains(l.data))
          () {
            mudou = true;
            return l.copyWith(kmManual: true);
          }()
        else
          l,
    ];
    if (!mudou) {
      await _set(_kMigracaoKmManualV79, '1');
      return;
    }
    await _setMany({
      _kLancamentos: jsonEncode(ajustados.map((e) => e.toJson()).toList()),
      _kMigracaoKmManualV79: '1',
    });
  }

  Future<List<Lancamento>> _listarLancamentosInterno() async {
    await _garantirMigracaoConfirmadoV75();
    await _garantirMigracaoKmManualV79();
    final raw = await _get(_kLancamentos);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    final items = list
        .map((e) => Lancamento.fromJson(e as Map<String, dynamic>))
        .toList();
    items.sort((a, b) => b.data.compareTo(a.data));
    return items;
  }

  Future<void> _gravar(List<Lancamento> items) =>
      _set(_kLancamentos, jsonEncode(items.map((e) => e.toJson()).toList()));

  @override
  Future<void> salvarLancamento(Lancamento l) =>
      _serializar(() => _salvarLancamentoInterno(l));

  Future<void> _salvarLancamentoInterno(Lancamento l) async {
    final items = await _listarLancamentosInterno();
    items.removeWhere((e) => e.data == l.data);
    items.add(l);
    await _gravar(items);
  }

  @override
  Future<bool> salvarLancamentoSeAusente(Lancamento l) => _serializar(() async {
    final atuais = await _listarLancamentosInterno();
    if (atuais.any((e) => e.data == l.data)) return false;
    atuais.add(l);
    await _gravar(atuais);
    return true;
  });

  @override
  Future<void> excluirLancamento(String data) =>
      _serializar(() => _excluirLancamentoInterno(data));

  Future<void> _excluirLancamentoInterno(String data) async {
    final items = await _listarLancamentosInterno();
    items.removeWhere((e) => e.data == data);
    await _gravar(items);
  }

  @override
  Future<ConfigMotorista> carregarConfig() =>
      _serializar(_carregarConfigInterno);

  Future<ConfigMotorista> _carregarConfigInterno() async {
    final raw = await _get(_kConfig);
    if (raw == null || raw.isEmpty) return const ConfigMotorista();
    return ConfigMotorista.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> salvarConfig(ConfigMotorista c) =>
      _serializar(() => _set(_kConfig, jsonEncode(c.toJson())));

  @override
  Future<List<Corrida>> listarCorridas(String data) =>
      _serializar(() => _listarCorridasInterno(data));

  Future<List<Corrida>> _listarCorridasInterno(String data) async {
    final raw = await _get(_kCorridas);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Corrida.fromJson(e as Map<String, dynamic>))
        .where((e) => e.data == data)
        .toList();
  }

  @override
  Future<void> adicionarCorrida(Corrida c) async {
    await adicionarCorridaComLancamento(c);
  }

  /// Executa a mutação e devolve o lançamento diário exato gravado na
  /// mesma operação serializada. O Firebase usa esse snapshot imutável;
  /// não deve reler o estado local mais tarde na fila remota.
  Future<Lancamento> adicionarCorridaComLancamento(Corrida c) =>
      _serializar(() => _adicionarCorridaInterno(c));

  Future<Lancamento> _adicionarCorridaInterno(Corrida entrada) async {
    // v75: manual nasce com identidade (chaveDedupe) pra
    // editar/excluir depois casarem no mesmo registro.
    final c = entrada.id.isEmpty && !entrada.automatica
        ? corridaComId(entrada, entrada.chaveDedupe)
        : entrada;
    final raw = await _get(_kCorridas);
    final list = raw == null || raw.isEmpty
        ? <dynamic>[]
        : jsonDecode(raw) as List<dynamic>;
    list.add(c.toJson());
    // Corrida manual e lancamento diario tambem formam uma
    // unica mutacao logica; persistir as duas chaves juntas.
    final items = await _listarLancamentosInterno();
    final hoje = items.where((e) => e.data == c.data).firstOrNull;
    items.removeWhere((e) => e.data == c.data);
    final particular = c.origem == 'Particular';
    final lancamento = Lancamento(
      data: c.data,
      bruto: (hoje?.bruto ?? 0) + (particular ? 0 : c.valorConfirmado),
      km: hoje?.km ?? 0,
      combustivel: hoje?.combustivel ?? 0,
      alimentacao: hoje?.alimentacao ?? 0,
      outros: hoje?.outros ?? 0,
      bonus: (hoje?.bonus ?? 0) + (particular ? c.valorConfirmado : 0),
      origemImportada: hoje?.origemImportada ?? '',
      kmManual: hoje?.kmManual ?? false,
    );
    items.add(lancamento);
    await _setMany({
      _kCorridas: jsonEncode(list),
      _kLancamentos: jsonEncode(items.map((e) => e.toJson()).toList()),
    });
    return lancamento;
  }

  Future<List<Corrida>> _todasCorridas() async {
    await _garantirMigracaoConfirmadoV75();
    final raw = await _get(_kCorridas);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Corrida.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> _gravarCorridas(List<Corrida> corridas) =>
      _set(_kCorridas, jsonEncode(corridas.map((e) => e.toJson()).toList()));

  @override
  Future<List<Corrida>> listarTodasCorridas() => _serializar(_todasCorridas);

  // v21: corrida automática sem valor (em andamento na Uber, que
  // não mostra R$ na tela, ou pendente de valor) não entra no km
  // do dia — km sem ganho distorceria o R$/km. Quando o valor é
  // capturado/corrigido, o km entra junto.
  // v60: km consolida só com valor confirmado e km da corrida
  // (kmDestino) — trecho até o embarque sozinho não é km do dia.
  // v75: km consolida só de corrida confirmada (regra única),
  // inclusive confirmada de valor zero com km.
  double _kmAutomaticoDoDia(List<Corrida> corridas, String data) => corridas
      .where((e) => e.data == data && e.automatica && e.confirmado)
      .fold(0.0, (a, e) => a + e.kmConfirmado);

  // v40/v60: valor provisório (reajuste a confirmar ou lido da
  // tela por OCR) fica fora do bruto confirmado até o valor
  // final inequívoco ou a confirmação manual desmarcar.
  double _valorConfirmado(Corrida? c) => c?.valorConfirmado ?? 0;

  @override
  Future<void> registrarCorridaAutomatica(Corrida c) async {
    await registrarCorridaAutomaticaComLancamento(c);
  }

  Future<Lancamento> registrarCorridaAutomaticaComLancamento(Corrida c) =>
      _serializar(() => _registrarCorridaAutomaticaInterno(c));

  /// v75: fechamento do dia é snapshot (bruto/qtd do fechar).
  /// Excluir/editar/desfazer corrida de dia já fechado deixava
  /// o snapshot divergente do lançamento. Recalcula bruto e
  /// quantidade pela mesma fórmula do fecharDia, mantendo o
  /// kmFinal do odômetro; devolve a chave pra gravar na mesma
  /// transação, ou null se o dia não tem fechamento.
  Future<Map<String, String>?> _fechamentoRecalculado(
    List<Corrida> corridas,
    String data,
  ) async {
    final fechamentos = await _listarFechamentosInterno();
    final idx = fechamentos.indexWhere((e) => e.data == data);
    if (idx < 0) return null;
    final doDia = corridas.where((e) => e.data == data).toList();
    fechamentos[idx] = FechamentoDia(
      data: data,
      kmFinal: fechamentos[idx].kmFinal,
      brutoAcumulado: doDia.fold(0.0, (a, e) => a + _valorConfirmado(e)),
      // Mesma contagem do fecharDia v75: só confirmadas.
      qtdCorridas: doDia.where((e) => e.confirmado).length,
    );
    return {
      _kFechamentos: jsonEncode(fechamentos.map((e) => e.toJson()).toList()),
    };
  }

  Future<Lancamento> _registrarCorridaAutomaticaInterno(Corrida entrada) async {
    final corridas = await _todasCorridas();
    final kmAntes = _kmAutomaticoDoDia(corridas, entrada.data);
    var idx = corridas.indexWhere(
      (e) =>
          (entrada.id.isNotEmpty && e.id == entrada.id) ||
          (entrada.sessaoId.isNotEmpty && e.sessaoId == entrada.sessaoId),
    );
    // v75 identidade da manual legada (sem id/sessaoId): casa
    // pela combinação data/hora/origem entre registros também
    // sem id — editar valor muda a chaveDedupe, então ela não
    // serve de casamento aqui. Único candidato casa direto;
    // vários, só a chaveDedupe idêntica desempata (ambíguo de
    // verdade não funde no chute: insere como antes).
    if (idx < 0 && entrada.id.isEmpty && entrada.sessaoId.isEmpty) {
      final candidatos = <int>[
        for (var i = 0; i < corridas.length; i++)
          if (corridas[i].id.isEmpty &&
              corridas[i].sessaoId.isEmpty &&
              corridas[i].data == entrada.data &&
              corridas[i].hora == entrada.hora &&
              corridas[i].origem == entrada.origem)
            i,
      ];
      if (candidatos.length == 1) {
        idx = candidatos.single;
      } else if (candidatos.length > 1) {
        final exato = candidatos.where(
          (i) => corridas[i].chaveDedupe == entrada.chaveDedupe,
        );
        if (exato.length == 1) idx = exato.single;
      }
    }
    final anterior = idx >= 0 ? corridas[idx] : null;
    // Registro gravado ganha identidade estável: a do anterior
    // (ou a chaveDedupe original dele), nunca a derivada do
    // valor já editado.
    final c = entrada.id.isNotEmpty
        ? entrada
        : corridaComId(
            entrada,
            anterior == null
                ? entrada.chaveDedupe
                : (anterior.id.isNotEmpty ? anterior.id : anterior.chaveDedupe),
          );
    if (idx >= 0) {
      corridas[idx] = c;
    } else {
      corridas.add(c);
    }
    // Corrida e resumo diario sao um unico estado logico. Gravar
    // em duas chamadas permite crash entre elas e deixa o resumo
    // financeiro divergente; replay teria delta zero e nao repararia.
    final lancamentos = await _listarLancamentosInterno();
    final hoje = lancamentos.where((e) => e.data == c.data).firstOrNull;
    lancamentos.removeWhere((e) => e.data == c.data);
    final lancamento = calcularLancamentoAposCorridaAutomatica(
      atual: hoje,
      anterior: anterior,
      nova: c,
      kmAutomaticoAntes: kmAntes,
      kmAutomaticoDepois: _kmAutomaticoDoDia(corridas, c.data),
    );
    lancamentos.add(lancamento);
    await _setMany({
      _kCorridas: jsonEncode(corridas.map((e) => e.toJson()).toList()),
      _kLancamentos: jsonEncode(lancamentos.map((e) => e.toJson()).toList()),
      ...?await _fechamentoRecalculado(corridas, c.data),
    });
    return lancamento;
  }

  @override
  Future<void> excluirCorrida(Corrida c) async {
    await excluirCorridaComLancamento(c);
  }

  Future<Lancamento?> excluirCorridaComLancamento(Corrida c) =>
      _serializar(() => _excluirCorridaInterno(c));

  Future<Lancamento?> _excluirCorridaInterno(Corrida c) async {
    final corridas = await _todasCorridas();
    final idx = corridas.indexWhere(
      (e) =>
          (c.id.isNotEmpty && e.id == c.id) ||
          (c.sessaoId.isNotEmpty && e.sessaoId == c.sessaoId) ||
          e.chaveDedupe == c.chaveDedupe,
    );
    if (idx < 0) return null;
    // A chave de negócio recebida pode estar desatualizada e a corrida
    // efetiva encontrada pode pertencer a outra data. A base de km precisa
    // usar a data do registro removido, não a cópia recebida pela interface.
    final removida = corridas[idx];
    final kmAntes = _kmAutomaticoDoDia(corridas, removida.data);
    corridas.removeAt(idx);
    final lancamentos = await _listarLancamentosInterno();
    final hoje = lancamentos.where((e) => e.data == removida.data).firstOrNull;
    final kmAtual = hoje?.km ?? 0;
    final kmSegueAutomatico =
        !(hoje?.kmManual ?? false) && kmAtual <= kmAntes + 0.01;
    final particular = removida.origem == 'Particular';
    lancamentos.removeWhere((e) => e.data == removida.data);
    final lancamento = Lancamento(
      data: removida.data,
      bruto: (hoje?.bruto ?? 0) - (particular ? 0 : _valorConfirmado(removida)),
      km: kmSegueAutomatico
          ? _kmAutomaticoDoDia(corridas, removida.data)
          : kmAtual,
      combustivel: hoje?.combustivel ?? 0,
      alimentacao: hoje?.alimentacao ?? 0,
      outros: hoje?.outros ?? 0,
      bonus: (hoje?.bonus ?? 0) - (particular ? _valorConfirmado(removida) : 0),
      origemImportada: hoje?.origemImportada ?? '',
      kmManual: hoje?.kmManual ?? false,
    );
    lancamentos.add(lancamento);
    await _setMany({
      _kCorridas: jsonEncode(corridas.map((e) => e.toJson()).toList()),
      _kLancamentos: jsonEncode(lancamentos.map((e) => e.toJson()).toList()),
      // v75: snapshot do dia fechado acompanha a exclusão na
      // mesma transação (Desfazer recalcula de volta ao
      // registrar a cópia).
      ...?await _fechamentoRecalculado(corridas, removida.data),
    });
    return lancamento;
  }

  @override
  Future<void> restaurarCorrida(Corrida c) =>
      _serializar(() => _restaurarCorridaInterno(c));

  Future<void> _restaurarCorridaInterno(Corrida c) async {
    final corridas = await _todasCorridas();
    final existente = corridas.indexWhere(
      (e) =>
          (c.id.isNotEmpty && e.id == c.id) ||
          (c.sessaoId.isNotEmpty && e.sessaoId == c.sessaoId) ||
          e.chaveDedupe == c.chaveDedupe,
    );
    if (existente >= 0) return;
    corridas.add(c);
    await _gravarCorridas(corridas);
  }

  @override
  Future<bool> restaurarCorridaSeAusente(Corrida c) => _serializar(() async {
    final corridas = await _todasCorridas();
    final existe = corridas.any(
      (e) =>
          (c.id.isNotEmpty && e.id == c.id) ||
          (c.sessaoId.isNotEmpty && e.sessaoId == c.sessaoId) ||
          e.chaveDedupe == c.chaveDedupe,
    );
    if (existe) return false;
    corridas.add(c);
    await _gravarCorridas(corridas);
    return true;
  });

  @override
  Future<void> restaurarFechamento(FechamentoDia f) =>
      _serializar(() => _restaurarFechamentoInterno(f));

  Future<void> _restaurarFechamentoInterno(FechamentoDia f) async {
    final atuais = await _listarFechamentosInterno();
    atuais.removeWhere((e) => e.data == f.data);
    atuais.add(f);
    await _restaurarFechamentosInterno(atuais);
  }

  @override
  Future<bool> restaurarFechamentoSeAusente(FechamentoDia f) =>
      _serializar(() async {
        final atuais = await _listarFechamentosInterno();
        if (atuais.any((e) => e.data == f.data)) return false;
        atuais.add(f);
        await _restaurarFechamentosInterno(atuais);
        return true;
      });

  @override
  Future<FechamentoDia?> fecharDia(String data, double kmFinal) async =>
      (await fecharDiaComLancamento(data, kmFinal))?.fechamento;

  Future<({FechamentoDia fechamento, Lancamento? lancamento})?>
  fecharDiaComLancamento(String data, double kmFinal) =>
      _serializar(() => _fecharDiaInterno(data, kmFinal));

  Future<({FechamentoDia fechamento, Lancamento? lancamento})?>
  _fecharDiaInterno(String data, double kmFinal) async {
    final corridas = await _listarCorridasInterno(data);
    final bruto = corridas.fold(0.0, (a, e) => a + _valorConfirmado(e));
    final fechamento = FechamentoDia(
      data: data,
      kmFinal: kmFinal,
      brutoAcumulado: bruto,
      // v75: contagem do fechamento é de confirmadas;
      // agendada/cancelada/pendente não é corrida feita.
      qtdCorridas: corridas.where((e) => e.confirmado).length,
    );
    final raw = await _get(_kFechamentos);
    final list = raw == null || raw.isEmpty
        ? <dynamic>[]
        : jsonDecode(raw) as List<dynamic>;
    list.removeWhere((e) => (e as Map)['data'] == data);
    list.add(fechamento.toJson());
    // Fechamento e km final do dia sao um unico estado logico.
    final items = await _listarLancamentosInterno();
    final hoje = items.where((e) => e.data == data).firstOrNull;
    Lancamento? lancamento;
    if (hoje != null) {
      items.removeWhere((e) => e.data == data);
      lancamento = hoje.copyWith(km: kmFinal, kmManual: true);
      items.add(lancamento);
    } else {
      // v75: fechar dia sem lançamento cria o dia com o km
      // final e o confirmado separado apps/Particular —
      // antes o km final sumia dos relatórios.
      var brutoApps = 0.0;
      var bonusParticular = 0.0;
      for (final c in corridas) {
        if (c.origem == 'Particular') {
          bonusParticular += _valorConfirmado(c);
        } else {
          brutoApps += _valorConfirmado(c);
        }
      }
      lancamento = Lancamento(
        data: data,
        bruto: brutoApps,
        km: kmFinal,
        bonus: bonusParticular,
        kmManual: true,
      );
      items.add(lancamento);
    }
    await _setMany({
      _kFechamentos: jsonEncode(list),
      _kLancamentos: jsonEncode(items.map((e) => e.toJson()).toList()),
    });
    return (fechamento: fechamento, lancamento: lancamento);
  }

  @override
  Future<List<FechamentoDia>> listarFechamentos() =>
      _serializar(_listarFechamentosInterno);

  Future<List<FechamentoDia>> _listarFechamentosInterno() async {
    final raw = await _get(_kFechamentos);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => FechamentoDia.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Restauração vinda da nuvem (Firebase): grava as listas cruas sem
  /// passar pelas regras de acumulação de [adicionarCorrida]/[fecharDia].
  Future<void> restaurarCorridas(List<Corrida> corridas) => _serializar(
    () =>
        _set(_kCorridas, jsonEncode(corridas.map((e) => e.toJson()).toList())),
  );

  Future<void> restaurarFechamentos(List<FechamentoDia> fechamentos) =>
      _serializar(() => _restaurarFechamentosInterno(fechamentos));

  Future<void> _restaurarFechamentosInterno(List<FechamentoDia> fechamentos) =>
      _set(
        _kFechamentos,
        jsonEncode(fechamentos.map((e) => e.toJson()).toList()),
      );

  @override
  Future<List<ResumoMensalImportado>> listarResumosImportados() =>
      _serializar(_listarResumosImportadosInterno);

  Future<List<ResumoMensalImportado>> _listarResumosImportadosInterno() async {
    final raw = await _get(_kResumosImportados);
    if (raw == null || raw.isEmpty) return [];
    final items = (jsonDecode(raw) as List<dynamic>)
        .map((e) => ResumoMensalImportado.fromJson(e as Map<String, dynamic>))
        .toList();
    items.sort((a, b) => a.anoMes.compareTo(b.anoMes));
    return items;
  }

  @override
  Future<List<RegistroImportacao>> listarRegistrosImportacao() =>
      _serializar(_listarRegistrosImportacaoInterno);

  Future<List<RegistroImportacao>> _listarRegistrosImportacaoInterno() async {
    final raw = await _get(_kRegistrosImportacao);
    if (raw == null || raw.isEmpty) return [];
    return (jsonDecode(raw) as List<dynamic>)
        .map((e) => RegistroImportacao.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ResultadoRemocaoRetroativo> removerRetroativoImportado() =>
      _serializar(_removerRetroativoImportadoInterno);

  Future<ResultadoRemocaoRetroativo>
  _removerRetroativoImportadoInterno() async {
    final plano = planejarRemocaoRetroativo(
      await _listarLancamentosInterno(),
      await _todasCorridas(),
    );
    final resumos = await _listarResumosImportadosInterno();
    final registros = await _listarRegistrosImportacaoInterno();
    await _setMany({
      _kLancamentos: jsonEncode(
        plano.lancamentosFinais.map((e) => e.toJson()).toList(),
      ),
      _kCorridas: jsonEncode(
        plano.corridasFinais.map((e) => e.toJson()).toList(),
      ),
      _kResumosImportados: '[]',
      _kRegistrosImportacao: '[]',
    });
    return ResultadoRemocaoRetroativo(
      corridasRemovidas: plano.corridasRemovidas,
      diasRemovidos: plano.datasRemovidas.length,
      diasRestaurados: plano.datasRestauradas.length,
      resumosRemovidos: resumos.length,
      registrosRemovidos: registros.length,
      diasBonusNaoRestauravel: plano.diasBonusNaoRestauravel,
      faturamentoRemovido: plano.faturamentoRemovido,
    );
  }

  @override
  Future<bool> sincronizarRemocaoRetroativo() async => true;

  @override
  Future<void> limparTodosDados() => _serializar(_limparTodosDadosInterno);

  Future<void> _limparTodosDadosInterno() async {
    await _setMany({
      _kLancamentos: '[]',
      _kCorridas: '[]',
      _kFechamentos: '[]',
      _kResumosImportados: '[]',
      _kRegistrosImportacao: '[]',
    });
    // Configurações do motorista ficam: são ajuste, não dado lançado.
  }
}
