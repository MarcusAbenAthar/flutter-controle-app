import 'dart:convert';

/// A-03: caixa de saída durável do Firestore.
///
/// O que precisa subir pra nuvem fica gravado no aparelho até o
/// Firestore confirmar. Se o app fechar no meio, a operação
/// espera e tenta de novo — dinheiro não some por queda de
/// processo. Idempotente: mesmo id, mesmo destino, reaplicar
/// não duplica.
enum EstadoOutbox { pendente, enviando, sincronizado, falhou }

/// Estado resumido para a tela Conta. Não expõe payloads nem
/// identificadores; só informa o que ainda aguarda confirmação.
class EstadoSincronizacaoOutbox {
  const EstadoSincronizacaoOutbox({
    this.carregando = false,
    this.semConta = false,
    this.bloqueada = false,
    this.falhaPersistencia = false,
    this.pendentes = 0,
    this.falhas = 0,
    this.esperaRetry,
    this.motivoFalha = '',
  });

  final bool carregando;
  final bool semConta;
  final bool bloqueada;
  final bool falhaPersistencia;
  final int pendentes;
  final int falhas;
  final Duration? esperaRetry;
  final String motivoFalha;

  bool get requerAtencao => bloqueada || falhaPersistencia || falhas > 0;

  String get titulo {
    if (carregando) return 'Verificando sincronização';
    if (requerAtencao) return 'Sincronização precisa de atenção';
    if (pendentes > 0) return 'Sincronização em andamento';
    if (semConta) return 'Dados somente neste aparelho';
    return 'Tudo sincronizado';
  }

  String get mensagem {
    if (carregando) return 'Conferindo se há alterações aguardando envio.';
    if (falhaPersistencia) {
      return 'Não consegui guardar a fila de envio neste aparelho. '
          'Os dados continuam no aparelho; a sincronização tentará se recuperar.';
    }
    if (bloqueada) {
      return 'Envio pausado até confirmar que esta conta é dona dos dados. '
          'Nada é enviado para outra conta.';
    }
    if (falhas > 0) {
      final motivo = motivoFalha.isEmpty ? 'falha na nuvem' : motivoFalha;
      final espera = esperaRetry == null
          ? ''
          : esperaRetry!.inSeconds < 60
              ? ' Nova tentativa automática em menos de 1 minuto.'
              : ' Nova tentativa automática em até '
                    '${(esperaRetry!.inSeconds + 59) ~/ 60} minutos.';
      return '$falhas envio(s) falharam ($motivo). '
          'As alterações continuam guardadas neste aparelho.$espera';
    }
    if (pendentes > 0) {
      return '$pendentes alteração(ões) aguardando confirmação da nuvem.';
    }
    if (semConta) {
      return 'Os dados ficam neste aparelho. Entre na conta para sincronizar.';
    }
    return 'Suas alterações já foram confirmadas na nuvem.';
  }

  factory EstadoSincronizacaoOutbox.calcular({
    required List<OperacaoOutbox> operacoes,
    required String? uid,
    bool carregando = false,
    bool bloqueada = false,
    bool falhaPersistencia = false,
    Duration? esperaRetry,
    String motivoFalha = '',
  }) {
    if (uid == null) {
      return EstadoSincronizacaoOutbox(
        carregando: carregando,
        semConta: true,
        bloqueada: bloqueada,
        falhaPersistencia: falhaPersistencia,
        esperaRetry: esperaRetry,
        motivoFalha: motivoFalha,
      );
    }
    final minhas = operacoes.where((op) => op.uid == uid);
    final pendentes = minhas
        .where((op) => op.estado != EstadoOutbox.sincronizado)
        .toList();
    return EstadoSincronizacaoOutbox(
      carregando: carregando,
      semConta: false,
      bloqueada: bloqueada,
      falhaPersistencia: falhaPersistencia,
      pendentes: pendentes.length,
      falhas: pendentes.where((op) => op.estado == EstadoOutbox.falhou).length,
      esperaRetry: esperaRetry,
      motivoFalha: motivoFalha,
    );
  }
}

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
  ///
  /// Compactação por documento: o payload é sempre o documento
  /// inteiro (set sem merge) ou a exclusão dele, então só o
  /// estado final de cada documento importa. Uma operação nova
  /// aposenta as anteriores do mesmo documento ainda não
  /// enviadas — editar o mesmo dia dez vezes offline deixa uma
  /// operação só, com o valor mais novo. A que está `enviando`
  /// fica: o envio dela já saiu e a marcação de resultado
  /// precisa encontrá-la pelo id; a nova entra atrás e sobe
  /// depois, na ordem.
  void enfileirar(OperacaoOutbox op) {
    _ops.removeWhere(
      (o) =>
          o.id == op.id ||
          (o.uid == op.uid &&
              o.colecao == op.colecao &&
              o.documento == op.documento &&
              o.estado != EstadoOutbox.enviando),
    );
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

  /// Firestore confirmou [op]: ela sai da caixa junto com
  /// qualquer operação mais antiga do mesmo documento (ex.: a
  /// que falhou enquanto esta, mais nova, subia). Sem isso, o
  /// retry da antiga sobrescreveria o estado novo com payload
  /// velho. Operação mais nova do mesmo documento, enfileirada
  /// durante o envio, fica esperando a vez dela.
  ///
  /// Se [op] já não está na caixa (expurgada durante o envio,
  /// ex.: limpar todos os dados), nada é removido: quem entrou
  /// depois do expurgo é dado novo e não pode sumir.
  void marcarSincronizado(OperacaoOutbox op) {
    final i = _ops.indexWhere((o) => o.id == op.id);
    if (i < 0) return;
    final restantes = <OperacaoOutbox>[];
    for (var j = 0; j < _ops.length; j++) {
      final o = _ops[j];
      final mesmaCasa =
          o.uid == op.uid &&
          o.colecao == op.colecao &&
          o.documento == op.documento;
      if (j <= i && mesmaCasa) continue;
      restantes.add(o);
    }
    _ops
      ..clear()
      ..addAll(restantes);
  }

  /// Expurga operações pelo critério de quem chama (limpar
  /// dados da conta, remoção do retroativo). Devolve quantas
  /// saíram. Operação expurgada nunca sobe: é assim que uma
  /// escrita pendente não ressuscita dado já apagado.
  int removerOnde(bool Function(OperacaoOutbox op) criterio) {
    final antes = _ops.length;
    _ops.removeWhere(criterio);
    return antes - _ops.length;
  }

  /// Reconcilia payloads pendentes de uma coleção com o estado
  /// local atual: [atuais] traz, por documento, o payload novo
  /// ou `null` quando o documento não existe mais no local
  /// (a operação vira exclusão). Usado quando uma limpeza
  /// local muda documentos agregados (ex.: lançamento do dia
  /// após remover o retroativo) e o payload pendente, de antes
  /// da limpeza, ressuscitaria valor removido na nuvem.
  /// Exclusões pendentes e documentos fora do mapa não mudam.
  void substituirPayloads(
    String uid,
    String colecao,
    Map<String, Map<String, dynamic>?> atuais,
  ) {
    for (var i = 0; i < _ops.length; i++) {
      final o = _ops[i];
      if (o.uid != uid || o.colecao != colecao || o.excluir) continue;
      if (!atuais.containsKey(o.documento)) continue;
      final atual = atuais[o.documento];
      _ops[i] = OperacaoOutbox(
        id: o.id,
        uid: o.uid,
        colecao: o.colecao,
        documento: o.documento,
        dados: atual ?? const {},
        estado: o.estado,
        tentativas: o.tentativas,
        excluir: atual == null,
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

  /// Usa a menor tentativa entre as operações que falharam.
  /// Pendências ainda não tentadas não podem zerar o backoff
  /// de uma falha anterior quando a passada foi interrompida.
  static int tentativasParaRetry(Iterable<OperacaoOutbox> operacoes) {
    final tentativas = operacoes
        .where((op) => op.estado == EstadoOutbox.falhou)
        .map((op) => op.tentativas)
        .toList();
    if (tentativas.isEmpty) return 1;
    return tentativas.reduce((a, b) => a < b ? a : b);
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
