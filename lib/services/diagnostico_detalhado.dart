/// Depurador de tela TEMPORÁRIO (v22) — palavras do Marcus em
/// 23/12: "Não mascare nada, exiba tudo, é como se fosse um
/// depurador, um dump. Deixa registrar, mas quando resolver o
/// problema, a gente impede o registro. Não registrar em banco,
/// registrar em log."
///
/// Dump completo da árvore de acessibilidade da tela Uber/99
/// (hierarquia, posições, textos, contentDescription) SEM
/// máscara, gravado SOMENTE em arquivo de log local no aparelho
/// (depurador_tela.log): nunca em banco, nunca sincronizado,
/// nunca em backup. Temporário por desenho: interruptor na
/// Conta só para nível 3 (podeVerDebug; o texto da Conta não
/// promete desligar para quem não o vê), retenção de 144h e
/// máx. de 900 snapshots no arquivo nativo, limite de tamanho com
/// rotação, apagar manual. Compartilhar é ação manual dele e o
/// arquivo vai como está.
///
/// O registro permanente de corridas NÃO muda: sem nome de
/// passageiro, sem endereço completo, só bairro/cidade/UF. A
/// autorização do dump vale só para este log local temporário;
/// o log resumido antigo continua mascarado.

library;

// v71 capacidade triplicada (Marcus 22:05): espelho Dart
// 100 -> 300 snapshots, 48h -> 144h, 2 MiB -> 6 MiB. O
// arquivo nativo real triplica 300 -> 900 e 6 -> 18 MiB.
const int maxSnapshotsDiagnostico = 300;
const Duration retencaoDiagnostico = Duration(hours: 144);
const int maxBytesLogDepurador = 6 * 1024 * 1024;

/// Um nó da árvore de acessibilidade, como está na tela.
class NoArvoreDiagnostico {
  final int profundidade;
  final String classe;
  final int x, y, largura, altura;
  final String texto;
  final String descricao;
  final String idRecurso;
  final bool clicavel;
  final bool habilitado;
  const NoArvoreDiagnostico({
    required this.profundidade,
    required this.classe,
    this.x = 0,
    this.y = 0,
    this.largura = 0,
    this.altura = 0,
    this.texto = '',
    this.descricao = '',
    this.idRecurso = '',
    this.clicavel = false,
    this.habilitado = true,
  });
}

/// "Desenha" a árvore: uma linha por nó, indentada pela
/// profundidade, com classe, posição/tamanho e textos como
/// estão (dump sem máscara, só para o log local temporário).
String formatarSnapshotDiagnostico({
  required DateTime quando,
  required String pacote,
  required String fase,
  required List<NoArvoreDiagnostico> nos,
  bool truncado = false,
}) {
  String dois(int n) => n.toString().padLeft(2, '0');
  final b = StringBuffer()
    ..writeln(
      '=== ${quando.millisecondsSinceEpoch} '
      '${dois(quando.day)}/${dois(quando.month)} '
      '${dois(quando.hour)}:${dois(quando.minute)}:'
      '${dois(quando.second)} $pacote [$fase] '
      '(${nos.length} nós${truncado ? ', truncado' : ''}) ===',
    );
  for (final no in nos) {
    final classeCurta = no.classe.split('.').last;
    b.write(
      '${'  ' * no.profundidade}$classeCurta '
      '[${no.x},${no.y} ${no.largura}x${no.altura}]',
    );
    if (no.clicavel) b.write(' clicável');
    if (!no.habilitado) b.write(' desabilitado');
    if (no.idRecurso.isNotEmpty) b.write(' id=${no.idRecurso}');
    final texto = no.texto.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (texto.isNotEmpty) {
      b.write(' texto="${texto.replaceAll('"', "'")}"');
    }
    final desc = no.descricao.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (desc.isNotEmpty && desc != texto) {
      b.write(' desc="${desc.replaceAll('"', "'")}"');
    }
    b.writeln();
  }
  return b.toString().trimRight();
}

/// Assinatura da tela para dedupe: textos com dígitos
/// normalizados — km/min contando para baixo não geram dump
/// novo; tela nova (fase/sem-fase/ganhos) gera. Uso interno,
/// não é gravada.
String assinaturaTelaDiagnostico(List<NoArvoreDiagnostico> nos) {
  final textos = <String>{
    for (final no in nos)
      if (no.texto.trim().isNotEmpty)
        no.texto.trim().replaceAll(RegExp(r'\d'), '#'),
    for (final no in nos)
      if (no.descricao.trim().isNotEmpty)
        no.descricao.trim().replaceAll(RegExp(r'\d'), '#'),
  }.toList()..sort();
  return textos.join('|');
}

/// Hash curto e estável (FNV-1a) para dedupe de dumps.
String hashDiagnostico(String texto) {
  var h = 0x811c9dc5;
  for (final c in texto.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

class SnapshotDiagnostico {
  final int quandoMs;
  final String pacote;
  final String fase;
  final String hash;
  final String texto;
  const SnapshotDiagnostico({
    required this.quandoMs,
    required this.pacote,
    required this.fase,
    required this.hash,
    required this.texto,
  });
}

/// Rotação do log: fora os mais velhos que a retenção, fora
/// duplicados de hash (fica o mais recente), no máximo
/// [maxSnapshotsDiagnostico] e [maxBytesLogDepurador] — sempre
/// os mais recentes. Espelho da poda nativa do arquivo.
List<SnapshotDiagnostico> podarSnapshotsDiagnostico(
  List<SnapshotDiagnostico> snapshots, {
  required DateTime agora,
  int maximo = maxSnapshotsDiagnostico,
  Duration retencao = retencaoDiagnostico,
  int maxBytes = maxBytesLogDepurador,
}) {
  final corte = agora.millisecondsSinceEpoch - retencao.inMilliseconds;
  final ordenados = snapshots.where((s) => s.quandoMs >= corte).toList()
    ..sort((a, b) => a.quandoMs.compareTo(b.quandoMs));
  final vistos = <String>{};
  final semDuplicados = <SnapshotDiagnostico>[];
  for (final s in ordenados.reversed) {
    if (vistos.add('${s.pacote}|${s.hash}')) semDuplicados.add(s);
  }
  var recentes = semDuplicados.reversed.toList();
  if (recentes.length > maximo) {
    recentes = recentes.sublist(recentes.length - maximo);
  }
  var total = recentes.fold(0, (soma, s) => soma + s.texto.length + 2);
  while (total > maxBytes && recentes.length > 1) {
    total -= recentes.first.texto.length + 2;
    recentes = recentes.sublist(1);
  }
  return recentes;
}
