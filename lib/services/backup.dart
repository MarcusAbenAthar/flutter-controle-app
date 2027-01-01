import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/lancamento.dart';
import 'preferencias.dart';
import 'repository.dart';

/// Backup completo em JSON versionado (v14).
///
/// Importação MESCLA sem apagar nada: dia que já existe fica como
/// está (é pulado e contado no resumo), corrida que já existe não
/// duplica, fechamento existente fica. Num aparelho novo/vazio,
/// tudo entra. Configurações do backup só são aplicadas se o
/// motorista confirmar na tela (padrão: aplicar, pois restaurar
/// backup normalmente é trocar de aparelho).
const int versaoBackup = 1;
const String aplicativoBackup = 'controle-diario';

class BackupDados {
  final DateTime exportadoEm;
  final List<Lancamento> lancamentos;
  final List<Corrida> corridas;
  final List<FechamentoDia> fechamentos;
  final List<ResumoMensalImportado> resumosImportados;
  final List<RegistroImportacao> registrosImportacao;
  final ConfigMotorista config;
  final double metaDia;
  final String temaModo;
  final String graficoTipo;
  const BackupDados({
    required this.exportadoEm,
    required this.lancamentos,
    required this.corridas,
    required this.fechamentos,
    this.resumosImportados = const [],
    this.registrosImportacao = const [],
    required this.config,
    this.metaDia = 600,
    this.temaModo = 'sistema',
    this.graficoTipo = 'barras',
  });

  Map<String, dynamic> toJson() => {
        'aplicativo': aplicativoBackup,
        'versaoBackup': versaoBackup,
        'exportadoEm': exportadoEm.toIso8601String(),
        'lancamentos': lancamentos.map((e) => e.toJson()).toList(),
        'corridas': corridas.map((e) => e.toJson()).toList(),
        'fechamentos': fechamentos.map((e) => e.toJson()).toList(),
        if (resumosImportados.isNotEmpty)
          'resumosImportados':
              resumosImportados.map((e) => e.toJson()).toList(),
        if (registrosImportacao.isNotEmpty)
          'registrosImportacao':
              registrosImportacao.map((e) => e.toJson()).toList(),
        'configuracoes': {
          'motorista': config.toJson(),
          'metaDia': metaDia,
          'temaModo': temaModo,
          'graficoTipo': graficoTipo,
        },
      };

  String get resumo =>
      '${lancamentos.length} dias, ${corridas.length} corridas, '
      '${fechamentos.length} fechamentos'
      '${resumosImportados.isEmpty ? '' : ', ${resumosImportados.length} resumos mensais importados'}';
}

class BackupInvalidoException implements Exception {
  final String mensagem;
  const BackupInvalidoException(this.mensagem);
  @override
  String toString() => mensagem;
}

class ResultadoImportacao {
  final int diasImportados;
  final int diasPulados;
  final int corridasImportadas;
  final int corridasPuladas;
  final int fechamentosImportados;
  final bool configAplicada;
  const ResultadoImportacao({
    required this.diasImportados,
    required this.diasPulados,
    required this.corridasImportadas,
    required this.corridasPuladas,
    required this.fechamentosImportados,
    required this.configAplicada,
  });

  String get resumo =>
      'Importado: $diasImportados dias novos'
      '${diasPulados > 0 ? ' ($diasPulados já existiam e ficaram como estavam)' : ''}, '
      '$corridasImportadas corridas novas'
      '${corridasPuladas > 0 ? ' ($corridasPuladas já existiam)' : ''}, '
      '$fechamentosImportados fechamentos'
      '${configAplicada ? ', configurações aplicadas' : ''}.';
}

Future<BackupDados> montarBackup(ControleRepository repo) async {
  final prefs = Preferencias();
  final snapshot = await repo.obterSnapshot();
  return BackupDados(
    exportadoEm: DateTime.now(),
    lancamentos: snapshot.lancamentos,
    corridas: snapshot.corridas,
    fechamentos: snapshot.fechamentos,
    resumosImportados: snapshot.resumosImportados,
    registrosImportacao: snapshot.registrosImportacao,
    config: snapshot.config,
    metaDia: await prefs.metaDia(),
    temaModo: await prefs.temaModo(),
    graficoTipo: await prefs.graficoTipo(),
  );
}

String backupParaJson(BackupDados backup) =>
    const JsonEncoder.withIndent('  ').convert(backup.toJson());

bool _dataValida(String s) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (match == null) return false;
  final ano = int.parse(match.group(1)!);
  final mes = int.parse(match.group(2)!);
  final dia = int.parse(match.group(3)!);
  final data = DateTime.tryParse(s);
  return data != null &&
      data.year == ano &&
      data.month == mes &&
      data.day == dia;
}

/// Limites defensivos para impedir backups excessivos ou numericamente inválidos.
const int _maxRegistrosBackup = 100000;
const int _maxTextoBackup = 10 * 1024 * 1024;

void _validarEstruturaBackup(
  Object? valor, [
  String caminho = 'raiz',
  int profundidade = 0,
]) {
  if (profundidade > 64) {
    throw BackupInvalidoException(
      'Backup danificado: estrutura profunda demais em $caminho.',
    );
  }
  if (valor is num) {
    if (!valor.isFinite || valor.abs() > 1e12) {
      throw BackupInvalidoException('Backup danificado: número inválido em $caminho.');
    }
  } else if (valor is String) {
    if (valor.length > 4096) {
      throw BackupInvalidoException('Backup danificado: campo de texto excede o limite em $caminho.');
    }
  } else if (valor is Map) {
    for (final entrada in valor.entries) {
      _validarEstruturaBackup(entrada.value, '$caminho.${entrada.key}', profundidade + 1);
    }
  } else if (valor is List) {
    if (valor.length > _maxRegistrosBackup) {
      throw BackupInvalidoException('Backup danificado: lista excede o limite em $caminho.');
    }
    for (var i = 0; i < valor.length; i++) {
      _validarEstruturaBackup(valor[i], '$caminho[$i]', profundidade + 1);
    }
  }
}

/// Valida e interpreta o arquivo. Lança [BackupInvalidoException]
/// com mensagem simples em pt-BR quando não é um backup válido.
BackupDados analisarBackup(String texto) {
  try {
    return _analisarBackupInterno(texto);
  } on BackupInvalidoException {
    rethrow;
  } catch (_) {
    throw const BackupInvalidoException(
      'Backup danificado: há um campo com tipo ou formato inválido. Nenhum dado foi importado.',
    );
  }
}

BackupDados _analisarBackupInterno(String texto) {
  if (texto.length > _maxTextoBackup) {
    throw const BackupInvalidoException('Backup danificado: arquivo excede 10 MB.');
  }
  Object? bruto;
  try {
    bruto = jsonDecode(texto);
  } catch (_) {
    throw const BackupInvalidoException(
        'Este arquivo não é um backup válido do Controle Diário.');
  }
  if (bruto is! Map<String, dynamic>) {
    throw const BackupInvalidoException(
        'Este arquivo não é um backup válido do Controle Diário.');
  }
  final mapa = bruto;
  _validarEstruturaBackup(mapa);
  if (mapa['aplicativo'] != aplicativoBackup) {
    throw const BackupInvalidoException(
        'Este arquivo não é um backup do Controle Diário.');
  }
  final versao = (mapa['versaoBackup'] as num?)?.toInt() ?? 0;
  if (versao < 1 || versao > versaoBackup) {
    throw const BackupInvalidoException(
        'Este backup é de uma versão mais nova do app. '
        'Atualize o app para importar.');
  }
  List<Map<String, dynamic>> lista(
    String chave, {
    bool opcional = false,
  }) {
    final v = mapa[chave];
    if (v == null && opcional) return const [];
    if (v is! List ||
        v.any((item) => item is! Map<String, dynamic>)) {
      throw BackupInvalidoException(
          'Backup danificado: a lista "$chave" está inválida.');
    }
    return v.cast<Map<String, dynamic>>();
  }

  // Os três conjuntos e a configuração do motorista fazem parte do
  // formato exportado desde a v1. Aceitar sua ausência transformaria
  // um JSON truncado em backup vazio e poderia restaurar defaults.
  final lancamentos = lista('lancamentos')
      .map(Lancamento.fromJson)
      .toList();
  final corridas = lista('corridas')
      .map(Corrida.fromJson)
      .toList();
  final fechamentos = lista('fechamentos')
      .map(FechamentoDia.fromJson)
      .toList();
  if (lancamentos.any((e) => !_dataValida(e.data)) ||
      corridas.any((e) => !_dataValida(e.data)) ||
      fechamentos.any((e) => !_dataValida(e.data))) {
    throw const BackupInvalidoException(
      'Backup danificado: há uma data inválida nos registros.',
    );
  }
  final resumosImportados = lista('resumosImportados', opcional: true)
      .map(ResumoMensalImportado.fromJson)
      .where((e) => e.origem.isNotEmpty && e.anoMes.isNotEmpty)
      .toList();
  final registrosImportacao = lista('registrosImportacao', opcional: true)
      .map(RegistroImportacao.fromJson)
      .where((e) => e.chave.isNotEmpty)
      .toList();
  final configBruta = mapa['configuracoes'];
  if (configBruta is! Map<String, dynamic> ||
      configBruta['motorista'] is! Map<String, dynamic>) {
    throw const BackupInvalidoException(
      'Backup danificado: as configurações do motorista estão inválidas.',
    );
  }
  final exportadoEmTexto = mapa['exportadoEm'];
  if (exportadoEmTexto is! String || DateTime.tryParse(exportadoEmTexto) == null) {
    throw const BackupInvalidoException('Backup danificado: data de exportação inválida.');
  }
  final configJson = configBruta;
  final motoristaJson = configJson['motorista'] as Map<String, dynamic>;
  return BackupDados(
    exportadoEm: DateTime.parse(exportadoEmTexto),
    lancamentos: lancamentos,
    corridas: corridas,
    fechamentos: fechamentos,
    resumosImportados: resumosImportados,
    registrosImportacao: registrosImportacao,
    config: ConfigMotorista.fromJson(motoristaJson),
    metaDia: (configJson['metaDia'] as num?)?.toDouble() ?? 600,
    temaModo: configJson['temaModo'] as String? ?? 'sistema',
    graficoTipo: configJson['graficoTipo'] as String? ?? 'barras',
  );
}

/// Permite retomar uma importação interrompida: se o dia já existe
/// com os mesmos totais do backup, ainda podemos importar corridas
/// ausentes sem alterar o lançamento diário. Se houver divergência,
/// preservamos o dia local e pulamos as corridas daquele dia.
bool diaCompativelComBackup(Lancamento atual, Lancamento backup) =>
    atual.data == backup.data &&
    (atual.bruto - backup.bruto).abs() < 0.01 &&
    (atual.km - backup.km).abs() < 0.01 &&
    (atual.combustivel - backup.combustivel).abs() < 0.01 &&
    (atual.alimentacao - backup.alimentacao).abs() < 0.01 &&
    (atual.outros - backup.outros).abs() < 0.01 &&
    (atual.bonus - backup.bonus).abs() < 0.01 &&
    atual.origemImportada == backup.origemImportada;

/// Mescla o backup nos dados atuais sem apagar/sobrescrever o que
/// já existe. Corridas novas entram direto na lista (sem somar de
/// novo no bruto: o dia importado já traz o bruto fechado. Em dias
/// já existentes, só retomamos corridas se o lançamento local ainda
/// for idêntico ao do backup; divergência preserva o histórico local).
Future<ResultadoImportacao> importarBackup(
  ControleRepository repo,
  BackupDados backup, {
  bool aplicarConfig = true,
}) async {
  // v30/v31: retroativo removido por decisão do Marcus não
  // volta nem por backup antigo — e o importador de histórico
  // foi removido na v31, então dado importado é sempre pulado.
  const retroativoRemovido = true;
  final lancamentosAtuais = await repo.listarLancamentos();
  final lancamentosPorData = {
    for (final l in lancamentosAtuais) l.data: l,
  };
  var diasImportados = 0, diasPulados = 0;
  final diasNovos = <String>{};
  final diasCompativeis = <String>{};
  for (final l in backup.lancamentos) {
    if (retroativoRemovido && l.importado) {
      diasPulados++;
      continue;
    }
    final atual = lancamentosPorData[l.data];
    if (atual != null) {
      diasPulados++;
      if (diaCompativelComBackup(atual, l)) {
        diasCompativeis.add(l.data);
      }
      continue;
    }
    final inseriu = await repo.salvarLancamentoSeAusente(l);
    if (inseriu) {
      lancamentosPorData[l.data] = l;
      diasNovos.add(l.data);
      diasImportados++;
    } else {
      // Outra operacao criou o dia apos a leitura inicial; nao sobrescrever.
      diasPulados++;
      final atual = (await repo.listarLancamentos())
          .where((e) => e.data == l.data)
          .firstOrNull;
      if (atual != null && diaCompativelComBackup(atual, l)) {
        diasCompativeis.add(l.data);
      }
    }
  }

  final corridasExistentes = await repo.listarTodasCorridas();
  final idsExistentes = corridasExistentes
      .where((e) => e.id.isNotEmpty)
      .map((e) => e.id)
      .toSet();
  final sessoesExistentes = corridasExistentes
      .where((e) => e.sessaoId.isNotEmpty)
      .map((e) => e.sessaoId)
      .toSet();
  final chavesExistentes =
      corridasExistentes.map((e) => e.chaveDedupe).toSet();
  var corridasImportadas = 0, corridasPuladas = 0;
  for (final c in backup.corridas) {
    final diaDoBackup = backup.lancamentos.any((l) => l.data == c.data);
    final identidadeExistente =
        (c.id.isNotEmpty && idsExistentes.contains(c.id)) ||
        (c.sessaoId.isNotEmpty &&
            sessoesExistentes.contains(c.sessaoId)) ||
        chavesExistentes.contains(c.chaveDedupe);
    if ((retroativoRemovido && c.importada) ||
        identidadeExistente ||
        (diaDoBackup &&
            !diasNovos.contains(c.data) &&
            !diasCompativeis.contains(c.data))) {
      corridasPuladas++;
      continue;
    }
    final inseriu = await repo.restaurarCorridaSeAusente(c);
    if (!inseriu) {
      corridasPuladas++;
      continue;
    }
    if (c.id.isNotEmpty) idsExistentes.add(c.id);
    if (c.sessaoId.isNotEmpty) sessoesExistentes.add(c.sessaoId);
    chavesExistentes.add(c.chaveDedupe);
    corridasImportadas++;
  }

  final fechamentosExistentes =
      (await repo.listarFechamentos()).map((e) => e.data).toSet();
  var fechamentosImportados = 0;
  for (final f in backup.fechamentos) {
    if (fechamentosExistentes.contains(f.data)) continue;
    if (await repo.restaurarFechamentoSeAusente(f)) {
      fechamentosImportados++;
      fechamentosExistentes.add(f.data);
    }
  }

  // Resumos/registros importados nunca voltam por backup
  // (retroativo removido; importador removido na v31).

  if (aplicarConfig) {
    await repo.salvarConfig(backup.config);
    final prefs = Preferencias();
    await prefs.salvarMetaDia(backup.metaDia);
    // v53: valores restaurados são do próprio motorista.
    await prefs.salvarConfigExemplo(false);
    await prefs.salvarTemaModo(backup.temaModo);
    await prefs.salvarGraficoTipo(backup.graficoTipo);
  }

  return ResultadoImportacao(
    diasImportados: diasImportados,
    diasPulados: diasPulados,
    corridasImportadas: corridasImportadas,
    corridasPuladas: corridasPuladas,
    fechamentosImportados: fechamentosImportados,
    configAplicada: aplicarConfig,
  );
}

/// Ponte nativa para salvar/abrir arquivo (SAF do Android, sem
/// permissão de armazenamento).
class ServicoArquivoBackup {
  static const _channel =
      MethodChannel('br.com.marcusaben.controle/arquivos');

  /// Abre o seletor "salvar como" e grava o JSON. `false` se o
  /// motorista cancelar.
  Future<bool> salvarBackup(String nomeArquivo, String conteudo) async {
    try {
      return await _channel.invokeMethod<bool>('salvarArquivo',
              {'nome': nomeArquivo, 'conteudo': conteudo}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Abre o seletor de arquivo e devolve o conteúdo, ou null se
  /// cancelar/não conseguir ler.
  Future<String?> abrirBackup() async {
    try {
      return await _channel.invokeMethod<String>('abrirArquivo');
    } catch (_) {
      return null;
    }
  }

}
