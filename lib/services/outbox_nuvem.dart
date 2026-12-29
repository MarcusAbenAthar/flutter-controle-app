import 'dart:convert';

/// A-03: caixa de saída durável do Firestore.
///
/// O que precisa subir pra nuvem fica gravado no aparelho até o
/// Firestore confirmar. Se o app fechar no meio, a operação
/// espera e tenta de novo — dinheiro não some por queda de
/// processo. Idempotente: mesmo id, mesmo destino, reaplicar
/// não duplica.
enum EstadoOutbox { pendente, enviando, sincronizado, falhou }

class OperacaoOutbox {
  const OperacaoOutbox({
    required this.id,
    required this.uid,
    required this.colecao,
    required this.documento,
    required this.dados,
    this.estado = EstadoOutbox.pendente,
    this.tentativas = 0,
    this.excluir = false,
  });

  /// Único e estável: reaplicar a mesma operação não duplica.
  final String id;

  /// Dono: operação de uma conta nunca sobe em outra.
  final String uid;
  final String colecao;
  final String documento;

  /// Conteúdo já no formato do Firestore (sem nome de
  /// passageiro nem endereço completo, como todo o app).
  final Map<String, dynamic> dados;
  final EstadoOutbox estado;
  final int tentativas;
  final bool excluir;

  OperacaoOutbox copiar({EstadoOutbox? estado, int? tentativas}) =>
      OperacaoOutbox(
        id: id,
        uid: uid,
        colecao: colecao,
        documento: documento,
        dados: dados,
        estado: estado ?? this.estado,
        tentativas: tentativas ?? this.tentativas,
        excluir: excluir,
      );

  Map<String, dynamic> paraJson() => {
    'id': id,
    'uid': uid,
    'colecao': colecao,
    'documento': documento,
    'dados': dados,
    'estado': estado.name,
    'tentativas': tentativas,
    'excluir': excluir,
  };

  static OperacaoOutbox? deJson(Map<String, dynamic> j) {
    try {
      return OperacaoOutbox(
        id: j['id'] as String,
        uid: j['uid'] as String,
        colecao: j['colecao'] as String,
        documento: j['documento'] as String,
        dados: (j['dados'] as Map).cast<String, dynamic>(),
        estado: EstadoOutbox.values.byName(j['estado'] as String),
        tentativas: j['tentativas'] as int? ?? 0,
        excluir: j['excluir'] as bool? ?? false,
      );
    } catch (_) {
      return null; // item malformado não trava a fila inteira
    }
  }
}

/// Fila persistida como JSON (armazenamento local do aparelho).
class OutboxNuvem {
  OutboxNuvem(this._ops);
  final List<OperacaoOutbox> _ops;

  List<OperacaoOutbox> get operacoes => List.unmodifiable(_ops);

  /// Enfileira; mesmo id substitui (idempotente), nunca duplica.
  void enfileirar(OperacaoOutbox op) {
    _ops.removeWhere((o) => o.id == op.id);
    _ops.add(op);
  }

  /// Próximas a enviar para [uid], na ordem em que nasceram.
  /// Operação de outra conta fica esperando a conta certa.
  List<OperacaoOutbox> pendentesDe(String uid) => _ops
      .where(
        (o) =>
            o.uid == uid &&
            (o.estado == EstadoOutbox.pendente ||
                o.estado == EstadoOutbox.falhou),
      )
      .toList();

  void marcar(String id, EstadoOutbox estado) {
    final i = _ops.indexWhere((o) => o.id == id);
    if (i < 0) return;
    if (estado == EstadoOutbox.sincronizado) {
      _ops.removeAt(i); // confirmado: sai da caixa
    } else {
      _ops[i] = _ops[i].copiar(
        estado: estado,
        tentativas:
            estado == EstadoOutbox.falhou
                ? _ops[i].tentativas + 1
                : _ops[i].tentativas,
      );
    }
  }

  /// Recuperação pós-queda: o que estava "enviando" quando o
  /// processo morreu volta a pendente (reaplicar é idempotente).
  void recuperarAposQueda() {
    for (var i = 0; i < _ops.length; i++) {
      if (_ops[i].estado == EstadoOutbox.enviando) {
        _ops[i] = _ops[i].copiar(estado: EstadoOutbox.pendente);
      }
    }
  }

  /// Espera antes da próxima tentativa: cresce e tem teto.
  static Duration esperaRetry(int tentativas) {
    final segundos = 5 * (1 << tentativas.clamp(0, 6));
    return Duration(seconds: segundos.clamp(5, 300));
  }

  String serializar() =>
      jsonEncode(_ops.map((o) => o.paraJson()).toList());

  static OutboxNuvem desserializar(String? raw) {
    if (raw == null || raw.isEmpty) return OutboxNuvem([]);
    try {
      final lista = jsonDecode(raw) as List<dynamic>;
      return OutboxNuvem(
        lista
            .whereType<Map<String, dynamic>>()
            .map(OperacaoOutbox.deJson)
            .whereType<OperacaoOutbox>()
            .toList(),
      );
    } catch (_) {
      return OutboxNuvem([]);
    }
  }
}
