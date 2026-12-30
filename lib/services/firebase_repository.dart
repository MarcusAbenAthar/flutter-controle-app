import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/lancamento.dart';
import 'outbox_nuvem.dart';
import 'preferencias.dart';
import 'politica_migracao_contas.dart';
import 'remocao_retroativo.dart';
import 'repository.dart';

/// Firebase conectado (projeto `controle-app-base`, ver
/// `android/app/google-services.json`).
///
/// Desenho pensado para NÃO quebrar a abertura do app:
/// - Inicialização condicional com timeout: se o Firebase, o login ou a
///   rede falharem, o app abre e funciona 100% local, como antes.
/// - O armazenamento local continua sendo a fonte primária neste
///   aparelho (cache/fallback offline). Cada escrita vai primeiro para
///   o local e depois entra na caixa de saída durável (A-03,
///   `outbox_nuvem.dart`): a operação fica gravada no aparelho até o
///   Firestore confirmar, então fechar o app ou ficar sem rede não
///   perde o espelhamento. Leitura é sempre local.
/// - Login anônimo automático: cada instalação tem um `uid` e os dados
///   ficam em `usuarios/{uid}/...`, o que permite regras do Firestore
///   por usuário desde já. Na tela Conta o usuário anônimo pode ser
///   vinculado a e-mail/senha (mesmo uid, dados preservados) ou entrar
///   numa conta existente — login é opcional, nunca trava a abertura.
/// - Se o login anônimo ainda não estiver ativado no console, o app
///   abre local com o espelhamento desligado (`uid == null`) até um
///   login com e-mail/senha ligar a sincronização.
/// - Restauração: se o local estiver vazio (aparelho novo/reinstalação)
///   e houver dados na nuvem para o uid, eles são baixados para o local.
///   Se o local já tem dados, só migra quando o UID proprietário está
///   comprovado, e cada documento remoto só é criado se ausente ou
///   mantido se idêntico — divergente bloqueia sem sobrescrever.
///   Conta divergente e dados legados sem proprietário bloqueiam o
///   espelho (A-02, `politica_migracao_contas.dart`). Configuração
///   local sozinha não é dado a proteger nem prova de propriedade:
///   não bloqueia a restauração e nunca migra para cima da conta
///   (a config da nuvem vence quando existe).
const bool firebaseHabilitado = true;

/// Repository com Firebase criado na abertura, para a tela Conta ligar/
/// desligar o espelhamento quando o login muda. `null` se o Firebase
/// nem inicializou (app 100% local).
FirestoreRepository? firestoreRepo;

/// Textos/rótulos remotos (v16): documento global
/// `configuracao/textos` no Firestore, campos texto chave->rótulo.
/// As regras atuais (só `usuarios/{uid}`) NÃO liberam esse documento:
/// até o Marcus adicionar a regra de leitura em `configuracao` e
/// criar o documento no console, a leitura é negada/inexistente e o
/// app segue com padrões embutidos + cache, sem quebrar nada.
/// Nunca lança: qualquer falha devolve null.
Future<Map<String, dynamic>?> buscarTextosRemotos() async {
  if (!firebaseHabilitado || firestoreRepo == null) return null;
  try {
    final doc = await FirebaseFirestore.instance
        .collection('configuracao')
        .doc('textos')
        .get()
        .timeout(const Duration(seconds: 8));
    return doc.exists ? doc.data() : null;
  } catch (e) {
    debugPrint('Textos remotos indisponíveis, seguindo com padrões: $e');
    return null;
  }
}

/// Atualização automática (v24): documento global
/// `configuracao/atualizacao` (versionCode, versionName, url
/// HTTPS do APK, sha256), mesmo padrão dos textos remotos:
/// leitura autenticada, escrita só no console. Sem documento,
/// sem regra ou sem rede: null e silêncio. Nunca lança.
Future<Map<String, dynamic>?> buscarAtualizacaoRemota() async =>
    (await buscarAtualizacaoRemotaDetalhada()).doc;

/// v48: mesma leitura, mas distinguindo falha de rede/servidor
/// de documento ausente — o botão manual precisa dizer "não
/// consegui verificar" em vez de fingir que está atualizado.
/// Nunca lança.
Future<({Map<String, dynamic>? doc, bool erro})>
buscarAtualizacaoRemotaDetalhada() async {
  if (!firebaseHabilitado || firestoreRepo == null) {
    return (doc: null, erro: true);
  }
  try {
    final doc = await FirebaseFirestore.instance
        .collection('configuracao')
        .doc('atualizacao')
        .get()
        .timeout(const Duration(seconds: 8));
    return (doc: doc.exists ? doc.data() : null, erro: false);
  } catch (e) {
    debugPrint('Atualização remota indisponível: $e');
    return (doc: null, erro: true);
  }
}

/// Repository que o app usa. Nunca lança: qualquer falha de Firebase
/// resulta no [LocalRepository] puro.
Future<ControleRepository> criarRepository() async {
  final local = LocalRepository();
  if (!firebaseHabilitado) return local;
  try {
    await Firebase.initializeApp().timeout(const Duration(seconds: 10));
    final auth = FirebaseAuth.instance;
    var user = auth.currentUser;
    Future<UserCredential>? loginAnonimoPendente;
    if (user == null) {
      final tentativa = auth.signInAnonymously();
      try {
        user = (await tentativa.timeout(
          const Duration(seconds: 10),
        )).user;
      } on TimeoutException catch (e) {
        // O timeout não cancela o Future do Firebase Auth. Se o login
        // terminar depois do prazo, guardamos a conclusão para atualizar
        // o UID do repositório assim que ele existir.
        loginAnonimoPendente = tentativa;
        debugPrint('Firebase: login anônimo demorou; abrindo local ($e)');
      } catch (e) {
        // Anônimo ainda não ativado no console ou sem rede: abre local
        // com espelhamento desligado; login com e-mail/senha na tela
        // Conta liga a sincronização depois.
        debugPrint('Firebase: login anônimo indisponível ($e)');
      }
    }
    final repo = FirestoreRepository(
      local,
      FirebaseFirestore.instance,
      user?.uid,
    );
    firestoreRepo = repo;
    if (user != null) {
      final preferencias = Preferencias();
      final donoLocal = await preferencias.uidDonoDados();
      final uidMigrado = await preferencias.uidMigrado();
      final temDadosLocais = await local.temDadosParaMigracao();
      // Só atribui automaticamente um conjunto vazio ao UID anônimo
      // inicial. Dados legados sem proprietário comprovado não podem
      // ser "reivindicados" por um UID anônimo criado após logout.
      if (donoLocal == null &&
          user.isAnonymous &&
          !temDadosLocais &&
          (uidMigrado == null || uidMigrado == user.uid)) {
        await preferencias.salvarUidDonoDados(user.uid);
      } else if (donoLocal == null && uidMigrado == user.uid) {
        await preferencias.salvarUidDonoDados(user.uid);
      }
      // Restauração/migração em segundo plano; não segura a abertura.
      unawaited(
        repo.restaurarSeLocalVazio().catchError((Object e) {
          debugPrint('Firebase: restauração ignorada ($e)');
        }),
      );
    }
    final loginTardio = loginAnonimoPendente;
    if (loginTardio != null) {
      unawaited(loginTardio.then((credencial) async {
        final uidTardio = credencial.user?.uid;
        if (uidTardio != null && uidTardio != repo.uid) {
          await repo.trocarUsuario(uidTardio);
        }
      }).catchError((Object e) {
        debugPrint('Firebase: login anônimo tardio falhou ($e)');
      }));
    }
    return repo;
  } catch (e) {
    debugPrint('Firebase indisponível, seguindo local: $e');
    return local;
  }
}

/// Espelha os dados locais no Firestore em `usuarios/{uid}/`:
/// `lancamentos/{data}`, `corridas/{autoId}`, `fechamentos/{data}` e
/// `config/motorista`. Com `uid == null` (sem login), nada é espelhado.
///
/// A-03 (outbox durável): escrita espelhada não é mais closure em
/// memória. Depois que a mutação local confirma, ela vira
/// [OperacaoOutbox] gravada no aparelho (mesmo canal de
/// armazenamento local, commit síncrono) e só sai da caixa quando
/// o Firestore confirma. A drenagem roda em ordem, só para o uid
/// dono da operação e só enquanto ele é o uid logado — operação
/// de outra conta espera a conta certa voltar, nunca sobe na
/// conta errada. Falha marca `falhou`, agenda retry com espera
/// crescente e não trava as demais operações nem a interface.
///
/// Duas filas, papéis distintos:
/// - [_filaRegistro]: registrar/expurgar operações na caixa e
///   persistir. Nunca espera rede, então uma drenagem travada
///   offline não impede a próxima escrita de ficar durável.
/// - [_filaNuvem]: todo trabalho remoto (drenagem, migração/
///   restauração, limpezas na nuvem) serializado. Sem isso, um
///   set antigo pode terminar depois de um set/delete mais
///   recente e ressuscitar estado, e uma drenagem poderia subir
///   operação no meio do "limpar todos os dados".
class FirestoreRepository implements ControleRepository {
  final LocalRepository _local;
  final FirebaseFirestore _db;
  String? _uid;
  bool _sincronizacaoBloqueada = false;
  bool _falhaPersistenciaOutbox = false;
  Duration? _esperaRetry;
  String _motivoFalhaOutbox = '';

  final ValueNotifier<EstadoSincronizacaoOutbox> estadoSincronizacao =
      ValueNotifier(
        const EstadoSincronizacaoOutbox(carregando: true),
      );

  bool get sincronizacaoBloqueada => _sincronizacaoBloqueada;

  FirestoreRepository(this._local, this._db, this._uid);

  void _atualizarEstadoOutbox({bool carregando = false}) {
    estadoSincronizacao.value = EstadoSincronizacaoOutbox.calcular(
      operacoes: _outbox?.operacoes ?? const <OperacaoOutbox>[],
      uid: _uid,
      carregando: carregando,
      bloqueada: _sincronizacaoBloqueada,
      falhaPersistencia: _falhaPersistenciaOutbox,
      esperaRetry: _esperaRetry,
      motivoFalha: _motivoFalhaOutbox,
    );
  }

  /// Carrega a caixa para a Conta mostrar o estado real já na abertura.
  Future<void> atualizarEstadoSincronizacao() async {
    _atualizarEstadoOutbox(carregando: true);
    try {
      await _garantirOutbox();
      _atualizarEstadoOutbox();
    } catch (_) {
      _falhaPersistenciaOutbox = true;
      _motivoFalhaOutbox = 'não foi possível ler a fila local';
      _atualizarEstadoOutbox();
      _armarTimerRetry(OutboxNuvem.esperaRetry(1));
    }
  }

  String _motivoDaFalha(Object erro) {
    if (erro is TimeoutException) return 'tempo de resposta esgotado';
    if (erro is FirebaseException) {
      return switch (erro.code) {
        'unavailable' => 'sem conexão com a nuvem',
        'deadline-exceeded' => 'tempo de resposta esgotado',
        'permission-denied' => 'permissão recusada pelo servidor',
        'invalid-argument' => 'dados recusados pelo servidor',
        _ => 'falha na nuvem (${erro.code})',
      };
    }
    return 'falha inesperada na sincronização';
  }

  Future<void> _filaNuvem = Future.value();
  Future<void> _filaRegistro = Future.value();

  /// Caixa carregada do aparelho; `null` até a primeira leitura.
  OutboxNuvem? _outbox;
  Future<OutboxNuvem>? _carregandoOutbox;

  /// Retry agendado após falha de drenagem e coalescência de
  /// pedidos de drenagem (a drenagem lê a caixa ao rodar, então
  /// um pedido na fila cobre os seguintes).
  Timer? _timerRetry;
  bool _drenagemNaFila = false;
  int _contadorOps = 0;

  /// Teto de espera por confirmação de uma operação direta na
  /// nuvem (drenagem do outbox, migração, restauração e limpezas).
  /// Sem rede, o Future do Firestore fica pendente até a conexão
  /// voltar; sem teto, a fila remota (e a interface atrás de uma
  /// limpeza) travaria por tempo indeterminado. O timeout NÃO
  /// declara sucesso: quem chamou trata a falha (retry, bloqueio
  /// ou erro ao usuário). Se a escrita original pousar depois,
  /// pousa na ordem em que foi submetida ao SDK; nas escritas
  /// diretas ela é idempotente por construção (criar-se-ausente
  /// transacional, delete e tombstone repetíveis).
  static const _timeoutOperacaoNuvem = Duration(seconds: 15);

  /// Coleções do retroativo removido (v30/v31). As regras atuais
  /// do Firestore não as liberam: `get()` nelas responde
  /// permission-denied, o que significa "nada acessível a
  /// limpar", nunca falha da restauração/limpeza inteira.
  static const _colecoesLegadasImportacao = [
    'resumosImportados',
    'registrosImportacao',
  ];

  /// Lista uma coleção legada de importação para limpeza.
  /// Permission-denied (coleção fora das regras) vira `null` =
  /// nada a limpar; qualquer outra falha, inclusive timeout,
  /// propaga para o chamador tratar.
  Future<QuerySnapshot<Map<String, dynamic>>?> _listarColecaoLegada(
    DocumentReference<Map<String, dynamic>> raiz,
    String colecao,
  ) async {
    try {
      return await raiz
          .collection(colecao)
          .get()
          .timeout(_timeoutOperacaoNuvem);
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
      debugPrint(
        'Firebase: coleção legada $colecao fora das regras '
        '(permission-denied); nada a limpar nela.',
      );
      return null;
    }
  }

  Future<void> _enfileirarNuvem(Future<void> Function() operacao) {
    final proxima = _filaNuvem.then((_) => operacao());
    _filaNuvem = proxima.then<void>(
      (_) {},
      onError: (Object erro, StackTrace pilha) {
        debugPrint('Firebase: operação remota falhou ($erro)');
      },
    );
    return proxima;
  }

  Future<void> _enfileirarRegistro(Future<void> Function() tarefa) {
    final proxima = _filaRegistro.then((_) => tarefa());
    _filaRegistro = proxima.then<void>(
      (_) {},
      onError: (Object erro, StackTrace pilha) {
        debugPrint('Firebase: registro no outbox falhou ($erro)');
      },
    );
    return proxima;
  }

  String? get uid => _uid;

  String _idDocumentoCorrida(Corrida corrida) =>
      corrida.id.isNotEmpty
          ? corrida.id
          : corrida.sessaoId.isNotEmpty
              ? corrida.sessaoId
              : corrida.chaveDedupe;


  /// Login mudou (entrou, vinculou, saiu): passa a espelhar para o novo
  /// uid. Só migra dados locais quando o UID proprietário coincide,
  /// documento a documento sem sobrescrever remoto divergente; se o
  /// local estiver vazio, restaura a conta de destino. Falhas deixam
  /// o espelhamento bloqueado.
  Future<void> trocarUsuario(String? novoUid, {bool migrar = true}) {
    // Atualiza a identidade ativa imediatamente após a mudança confirmada
    // pelo Firebase Auth. Operações já na caixa mantêm o uid dono
    // capturado na escrita; novas mutações capturam o novo uid. A
    // drenagem só envia operação do uid logado no momento do envio,
    // então pendência da conta anterior espera ela voltar.
    _uid = novoUid;
    _timerRetry?.cancel();
    _timerRetry = null;
    _esperaRetry = null;
    _sincronizacaoBloqueada = false;
    _atualizarEstadoOutbox();
    final transicao = _enfileirarNuvem(() async {
      if (novoUid == null) {
        _atualizarEstadoOutbox();
        return;
      }
      if (!migrar) {
        _sincronizacaoBloqueada = !await _podeEspelharPara(novoUid);
        _atualizarEstadoOutbox();
        return;
      }
      try {
        await _restaurarSeLocalVazioInterno(uidAlvo: novoUid);
        _sincronizacaoBloqueada = false;
        _atualizarEstadoOutbox();
      } catch (e) {
        _sincronizacaoBloqueada = true;
        _atualizarEstadoOutbox();
        debugPrint('Firebase: sincronização bloqueada após login ($e)');
      }
    });
    // Recuperação na troca de usuário: pendências do novo uid
    // (de sessão anterior neste aparelho) drenam atrás da
    // transição, sem segurar quem chamou esperando a rede.
    _agendarDrenagem();
    return transicao;
  }

  DocumentReference<Map<String, dynamic>>? _raizDoUid(String? uid) =>
      uid == null ? null : _db.collection('usuarios').doc(uid);

  Future<bool> _podeEspelharPara(String? uidAlvo) async {
    final preferencias = Preferencias();
    return podeEspelharParaConta(
      uidAlvo: uidAlvo,
      uidDonoDados: await preferencias.uidDonoDados(),
      uidMigrado: await preferencias.uidMigrado(),
    );
  }

  bool _valoresIguais(Object? a, Object? b) {
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final chave in a.keys) {
        if (!b.containsKey(chave) || !_valoresIguais(a[chave], b[chave])) {
          return false;
        }
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_valoresIguais(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }

  /// Cria o documento se ausente; se já existir, só aceita conteúdo idêntico.
  /// A transação fecha a janela entre consultar o destino e gravar nele.
  Future<void> _gravarMigracaoSeAusenteOuIdentico(
    DocumentReference<Map<String, dynamic>> referencia,
    Map<String, dynamic> dados,
  ) async {
    await _db
        .runTransaction((transacao) async {
          final atual = await transacao.get(referencia);
          final decisao = decidirDocumentoMigracao(
            existeRemoto: atual.exists,
            conteudoIdentico: _valoresIguais(atual.data(), dados),
          );
          if (decisao == DecisaoDocumentoMigracao.criar) {
            transacao.set(referencia, dados);
            return;
          }
          if (decisao == DecisaoDocumentoMigracao.conflito) {
            throw StateError(
              'Conflito na migração: documento remoto já existe com conteúdo diferente.',
            );
          }
        })
        .timeout(_timeoutOperacaoNuvem);
  }

  // ------------------------------------------------------------------
  // A-03: caixa de saída durável
  // ------------------------------------------------------------------

  /// Carrega a caixa do aparelho uma única vez, recuperando o
  /// que estava `enviando` quando o processo morreu (volta a
  /// pendente; reaplicar é idempotente). Leitura que falha lança
  /// e NÃO marca a caixa como carregada: tratar caixa ilegível
  /// como vazia sobrescreveria operações pendentes no próximo
  /// persistir. Quem chama decide (retry agendado).
  Future<OutboxNuvem> _garantirOutbox() {
    final pronta = _outbox;
    if (pronta != null) return Future.value(pronta);
    return _carregandoOutbox ??= () async {
      try {
        final raw = await Preferencias().outboxNuvem();
        final caixa = OutboxNuvem.desserializar(raw);
        if (raw != null &&
            raw.isNotEmpty &&
            raw != '[]' &&
            caixa.operacoes.isEmpty) {
          // Conteúdo gravado que não virou operação nenhuma:
          // diagnóstico sem payload (nada de dado do motorista
          // em log), a caixa segue vazia em vez de travar.
          debugPrint(
            'Firebase: outbox gravado ilegível (${raw.length} '
            'caracteres), seguindo com caixa vazia',
          );
        }
        caixa.recuperarAposQueda();
        _outbox = caixa;
        _atualizarEstadoOutbox();
        await _persistirOutbox();
        return caixa;
      } catch (e) {
        _carregandoOutbox = null;
        _falhaPersistenciaOutbox = true;
        _motivoFalhaOutbox = 'não foi possível ler a fila local';
        _atualizarEstadoOutbox();
        debugPrint('Firebase: leitura do outbox falhou, retry depois ($e)');
        rethrow;
      }
    }();
  }

  /// Persiste a caixa inteira (commit síncrono no canal nativo).
  /// Serializar e disparar a escrita acontecem sem await no
  /// meio, e o executor nativo confirma em ordem de chamada:
  /// a última persistência disparada é sempre o estado mais
  /// novo. Falha não derruba nada — a caixa em memória continua
  /// valendo e a próxima mutação persiste tudo de novo — mas
  /// fica registrada, nunca silenciosa.
  Future<void> _persistirOutbox() async {
    final caixa = _outbox;
    if (caixa == null) return;
    final String raw;
    try {
      raw = caixa.serializar();
    } catch (e) {
      _falhaPersistenciaOutbox = true;
      _motivoFalhaOutbox = 'não foi possível preparar a fila local';
      _atualizarEstadoOutbox();
      debugPrint('Firebase: outbox não serializável ($e)');
      _armarTimerRetry(OutboxNuvem.esperaRetry(1));
      return;
    }
    final gravou = await Preferencias().salvarOutboxNuvem(raw);
    _falhaPersistenciaOutbox = !gravou;
    if (gravou) {
      if (_motivoFalhaOutbox == 'não foi possível guardar a fila local' ||
          _motivoFalhaOutbox == 'não foi possível preparar a fila local') {
        _motivoFalhaOutbox = '';
      }
    } else {
      _motivoFalhaOutbox = 'não foi possível guardar a fila local';
      debugPrint(
        'Firebase: outbox não persistiu no aparelho; '
        '${caixa.operacoes.length} operação(ões) só em memória',
      );
      _armarTimerRetry(OutboxNuvem.esperaRetry(1));
    }
    _atualizarEstadoOutbox();
  }

  String _novoIdOp() =>
      'op-${DateTime.now().microsecondsSinceEpoch}-${_contadorOps++}';

  OperacaoOutbox _opSet(
    String uid,
    String colecao,
    String documento,
    Map<String, dynamic> dados,
  ) => OperacaoOutbox(
    id: _novoIdOp(),
    uid: uid,
    colecao: colecao,
    documento: documento,
    dados: dados,
  );

  OperacaoOutbox _opExcluir(String uid, String colecao, String documento) =>
      OperacaoOutbox(
        id: _novoIdOp(),
        uid: uid,
        colecao: colecao,
        documento: documento,
        dados: const {},
        excluir: true,
      );

  /// Reserva a posição na fila de registro antes de a mutação
  /// local terminar, preservando a ordem entre gravações, troca
  /// de conta e expurgos (limpar dados). O payload só nasce do
  /// resultado local confirmado: mutação local que falha não
  /// gera operação. Registrada e persistida a operação, a
  /// drenagem é agendada sem bloquear a interface.
  ///
  /// Janela residual conhecida: morte do processo entre o commit
  /// local e o persistir da operação perde o espelhamento dessa
  /// escrita (o dado local fica; a próxima edição do documento
  /// ou uma migração o sobe). Fechar essa janela exigiria gravar
  /// local + caixa na mesma transação do canal nativo.
  ///
  /// A-02 (propriedade): o espelho só nasce se o conjunto
  /// local não pertencer comprovadamente a outra conta; dono
  /// divergente descarta a operação (o dado local fica) e
  /// marca a sincronização bloqueada. Dono igual com migração
  /// ainda não concluída — ou dono ainda não atribuído em
  /// aparelho vazio — registra durável e a drenagem segura
  /// até [podeEspelharParaConta] confirmar dono e migração:
  /// nunca sobe para a conta errada nem antes da prova.
  void _espelharApos<T>(
    Future<T> mutacao,
    List<OperacaoOutbox> Function(String uid, T resultado) montar, {
    required String? uidAlvo,
  }) {
    final uid = uidAlvo;
    if (uid == null) return;
    final registro = _enfileirarRegistro(() async {
      final T resultado;
      try {
        resultado = await mutacao;
      } catch (_) {
        return; // erro local é do chamador; sem mutação, sem espelho
      }
      final ops = montar(uid, resultado)
          .where((op) {
            // Documento vazio ou com '/' nunca é aceito pelo
            // Firestore: sem o filtro, viraria operação venenosa
            // tentando para sempre. Descartar com registro é o
            // mesmo destino que a escrita direta tinha (lançava).
            final valido =
                op.documento.isNotEmpty && !op.documento.contains('/');
            if (!valido) {
              debugPrint(
                'Firebase: espelhamento descartado, documento '
                'inválido em ${op.colecao}',
              );
            }
            return valido;
          })
          .toList();
      if (ops.isEmpty) return;
      // A-02: dado de outra conta comprovada não vira operação
      // para este uid — nem fica na caixa esperando uma troca
      // futura de dono ressuscitá-lo na conta errada.
      final donoDados = await Preferencias().uidDonoDados();
      if (donoDados != null && donoDados != uid) {
        _sincronizacaoBloqueada = true;
        _atualizarEstadoOutbox();
        debugPrint(
          'Firebase: espelhamento descartado; os dados locais '
          'pertencem a outra conta.',
        );
        return;
      }
      final caixa = await _garantirOutbox();
      for (final op in ops) {
        caixa.enfileirar(op);
      }
      await _persistirOutbox();
    });
    unawaited(
      registro.then(
        (_) => _agendarDrenagem(),
        onError: (Object e) {
          debugPrint('Firebase: espelhamento não registrado ($e)');
          _agendarRetryGenerico();
        },
      ),
    );
  }

  /// Pede uma drenagem na fila remota. Pedidos repetidos com
  /// drenagem já na fila coalescem: ela lê a caixa ao rodar.
  void _agendarDrenagem() {
    if (_drenagemNaFila) return;
    _drenagemNaFila = true;
    unawaited(
      _enfileirarNuvem(() async {
        _drenagemNaFila = false;
        await _drenarOutbox();
      }).catchError((Object e) {
        debugPrint('Firebase: drenagem do outbox falhou ($e)');
        _agendarRetryGenerico();
      }),
    );
  }

  void _agendarRetryGenerico() =>
      _armarTimerRetry(OutboxNuvem.esperaRetry(1));

  void _armarTimerRetry(Duration espera) {
    _timerRetry?.cancel();
    _esperaRetry = espera;
    _atualizarEstadoOutbox();
    _timerRetry = Timer(espera, () {
      _timerRetry = null;
      _esperaRetry = null;
      _atualizarEstadoOutbox();
      _agendarDrenagem();
    });
  }

  /// Drena as pendências do uid logado, na ordem em que
  /// nasceram. Só sai da caixa o que o Firestore confirmou.
  /// Falha de uma operação (permissão, documento inválido) não
  /// trava as outras; falha de rede/timeout encerra a passada
  /// (as restantes esperam o retry em vez de cada uma gastar o
  /// timeout segurando a fila remota). Troca de conta no meio
  /// encerra a passada: pendência do uid anterior espera ele
  /// voltar, e [trocarUsuario] já agendou a drenagem do novo.
  Future<void> _drenarOutbox() async {
    final uid = _uid;
    if (uid == null) {
      _atualizarEstadoOutbox();
      return;
    }
    if (!await _podeEspelharPara(uid)) {
      // A-02: sem dono e migração comprovados para o uid
      // logado, nada drena. As operações ficam duráveis na
      // caixa; a transição/restauração que provar o dono
      // agenda nova drenagem. Sem retry por timer: quem
      // destrava é a prova de propriedade, não o relógio.
      // Dono já provado com migração em curso não é bloqueio:
      // é só espera, sem alarmar a tela Conta.
      if (await Preferencias().uidDonoDados() != uid) {
        _sincronizacaoBloqueada = true;
      }
      _atualizarEstadoOutbox();
      debugPrint(
        'Firebase: drenagem do outbox segurada; propriedade/'
        'migração não comprovada para o UID logado.',
      );
      return;
    }
    _sincronizacaoBloqueada = false;
    final caixa = await _garantirOutbox();
    _atualizarEstadoOutbox();
    final tentadas = <String>{};
    var houveFalha = false;
    try {
      while (_uid == uid) {
        final pendentes = caixa
            .pendentesDe(uid)
            .where((op) => !tentadas.contains(op.id))
            .toList();
        if (pendentes.isEmpty) break;
        var redeFora = false;
        for (final op in pendentes) {
          if (_uid != uid) break;
          tentadas.add(op.id);
          caixa.marcar(op.id, EstadoOutbox.enviando);
          _atualizarEstadoOutbox();
          try {
            final doc = _db
                .collection('usuarios')
                .doc(uid)
                .collection(op.colecao)
                .doc(op.documento);
            if (op.excluir) {
              await doc.delete().timeout(_timeoutOperacaoNuvem);
            } else {
              await doc.set(op.dados).timeout(_timeoutOperacaoNuvem);
            }
            // Só após a confirmação: sai da caixa (e aposenta
            // versão antiga do mesmo documento que tenha falhado).
            caixa.marcarSincronizado(op);
            _atualizarEstadoOutbox();
          } catch (e) {
            houveFalha = true;
            _motivoFalhaOutbox = _motivoDaFalha(e);
            caixa.marcar(op.id, EstadoOutbox.falhou);
            _atualizarEstadoOutbox();
            debugPrint(
              'Firebase: outbox ${op.colecao} não confirmou, '
              'retry agendado ($e)',
            );
            if (e is TimeoutException ||
                (e is FirebaseException && e.code == 'unavailable')) {
              redeFora = true;
              break;
            }
          }
        }
        if (redeFora) break;
      }
    } finally {
      // Persistir uma vez por passada, não por operação: o
      // commit reescreve o arquivo de preferências inteiro.
      // Morte no meio da passada só faz reenviar operação já
      // confirmada, o que é idempotente.
      await _persistirOutbox();
    }
    if (_uid != uid) return;
    final restantes = caixa.pendentesDe(uid);
    if ((houveFalha && restantes.isNotEmpty) ||
        _falhaPersistenciaOutbox) {
      final menorTentativas = OutboxNuvem.tentativasParaRetry(restantes);
      _armarTimerRetry(OutboxNuvem.esperaRetry(menorTentativas));
    } else {
      _timerRetry?.cancel();
      _timerRetry = null;
      _esperaRetry = null;
      if (restantes.isEmpty) _motivoFalhaOutbox = '';
      _atualizarEstadoOutbox();
    }
  }

  /// Se o local estiver vazio, baixa o snapshot deste UID. Se houver
  /// dados locais, exige proprietário correspondente; cada documento
  /// é criado se ausente, mantido se idêntico ou bloqueado se divergente.
  Future<void> restaurarSeLocalVazio() {
    final uidAlvo = _uid;
    // Recuperação pós-queda na abertura: pendências do uid
    // atual drenam antes da restauração/migração, para a nuvem
    // já ter o que ficou devendo quando a decisão baixar/subir
    // o histórico for tomada. Se a trava A-02 segurar essa
    // drenagem (dono/migração ainda não provados), a
    // restauração bem-sucedida agenda outra ao final.
    _agendarDrenagem();
    return _enfileirarNuvem(() async {
      try {
        await _restaurarSeLocalVazioInterno(uidAlvo: uidAlvo);
        _sincronizacaoBloqueada = false;
        _atualizarEstadoOutbox();
      } catch (_) {
        _sincronizacaoBloqueada = true;
        _atualizarEstadoOutbox();
        rethrow;
      }
    }).then((_) => _agendarDrenagem());
  }

  Future<void> _restaurarSeLocalVazioInterno({
    required String? uidAlvo,
  }) async {
    final raiz = _raizDoUid(uidAlvo);
    if (raiz == null) return;
    // v30/v31: retroativo removido por decisão do Marcus não
    // volta por restauração nem por migração do local, e o
    // importador foi removido: limpa a nuvem e grava o
    // tombstone sempre, sem depender de ele já existir.
    const retroativoRemovido = true;
    final temDadosLocais = await _local.temDadosParaMigracao();
    final preferencias = Preferencias();
    final uidDonoDados = await preferencias.uidDonoDados();
    final uidMigrado = await preferencias.uidMigrado();
    // A migração legada era cega: qualquer UID novo recebia o conjunto
    // local inteiro e podia sobrescrever os documentos remotos do mesmo dia.
    // Agora só o UID proprietário pode continuar; cada documento é criado
    // transacionalmente, mantido se idêntico ou tratado como conflito.
    if (temDadosLocais) {
      if (!podeMigrarDadosLocaisParaConta(
        temDadosLocais: true,
        uidDonoDados: uidDonoDados,
        uidDestino: uidAlvo!,
        uidMigrado: uidMigrado,
      )) {
        throw StateError(
          'Migração bloqueada: os dados locais não têm proprietário '
          'comprovado para esta conta. Nenhum documento remoto foi sobrescrito.',
        );
      }
      if (uidMigrado == uidAlvo) return;
    }
    final limpezaRetroativoOk = await _limparImportadoNaNuvemInterno(
      uidAlvo,
      duranteMigracao: true,
    );
    if (!limpezaRetroativoOk) {
      // Não marca a conta como migrada quando o tombstone/limpeza falha.
      // Uma tentativa posterior precisa repetir a sincronização.
      throw StateError('Não foi possível sincronizar a remoção do retroativo.');
    }
    if (temDadosLocais) {
      // Rele os dados depois da decisão para não migrar snapshots
      // capturados antes de uma gravação concorrente da interface.
      final locais = await _local.listarLancamentos();
      final corridasLocais = await _local.listarTodasCorridas();
      final fechamentosLocais = await _local.listarFechamentos();
      for (final l in locais) {
        if (retroativoRemovido && l.importado) continue;
        await _gravarMigracaoSeAusenteOuIdentico(
          raiz.collection('lancamentos').doc(l.data),
          l.toJson(),
        );
      }
      // Não publicar defaults locais sobre uma configuração remota já
      // existente. carregarConfig() devolve ConfigMotorista() quando a
      // chave nunca foi salva; isso não significa preferência explícita.
      if (await _local.temConfigSalva()) {
        final config = await _local.carregarConfig();
        await _gravarMigracaoSeAusenteOuIdentico(
          raiz.collection('config').doc('motorista'),
          config.toJson(),
        );
      }
      for (final f in fechamentosLocais) {
        await _gravarMigracaoSeAusenteOuIdentico(
          raiz.collection('fechamentos').doc(f.data),
          f.toJson(),
        );
      }
      for (final c in corridasLocais) {
        if (retroativoRemovido && c.importada) continue;
        await _gravarMigracaoSeAusenteOuIdentico(
          raiz.collection('corridas').doc(_idDocumentoCorrida(c)),
          c.toJson(),
        );
      }
      await preferencias.salvarUidDonoDados(uidAlvo!);
      await preferencias.salvarUidMigrado(uidAlvo);
      return;
    }
    // Baixa e valida todas as coleções antes de tocar no armazenamento
    // local. A substituição das listas é uma única transação SharedPrefs;
    // uma falha durante o download não deixa um snapshot pela metade.
    final snap = await raiz
        .collection('lancamentos')
        .get()
        .timeout(_timeoutOperacaoNuvem);
    final lancamentosNuvem = snap.docs
        .map((doc) => Lancamento.fromJson(doc.data()))
        .where((l) => !retroativoRemovido || !l.importado)
        .toList();
    final configDoc = await raiz
        .collection('config')
        .doc('motorista')
        .get()
        .timeout(_timeoutOperacaoNuvem);
    final configNuvem = configDoc.exists && configDoc.data() != null
        ? ConfigMotorista.fromJson(configDoc.data()!)
        : null;
    final fechSnap = await raiz
        .collection('fechamentos')
        .get()
        .timeout(_timeoutOperacaoNuvem);
    final fechamentosNuvem = fechSnap.docs
        .map((d) => FechamentoDia.fromJson(d.data()))
        .toList();
    final corridasSnap = await raiz
        .collection('corridas')
        .get()
        .timeout(_timeoutOperacaoNuvem);
    final corridasNuvem = corridasSnap.docs
        .map((d) => Corrida.fromJson(d.data()))
        .where((c) => !retroativoRemovido || !c.importada)
        .toList();
    final restaurou = await _local.restaurarSnapshotSeVazio(
      lancamentos: lancamentosNuvem,
      corridas: corridasNuvem,
      fechamentos: fechamentosNuvem,
      config: configNuvem,
    );
    if (!restaurou) {
      // O motorista criou dados enquanto o download estava em curso.
      // Não marca o uid como migrado: a próxima abertura fará a
      // migração do estado local, sem sobrescrever esses registros.
      return;
    }
    await preferencias.salvarUidDonoDados(uidAlvo!);
    await preferencias.salvarUidMigrado(uidAlvo);
    // A-02+A-03: o snapshot baixado é a verdade desta conta.
    // Pendência antiga deste uid na caixa nasceu de um conjunto
    // local anterior (possivelmente de outra conta, registrada
    // antes da trava de propriedade); com dono/migração agora
    // provados, drená-la sobrescreveria o remoto recém-baixado
    // com payload obsoleto. Expurga antes de qualquer drenagem
    // posterior a esta restauração. Falha aqui propaga com
    // dono/migração já salvos: a próxima abertura reconhece a
    // conta e não bloqueia o conjunto restaurado.
    await _expurgarPendenciasDoUid(uidAlvo);
  }

  @override
  Future<SnapshotControle> obterSnapshot() => _local.obterSnapshot();

  @override
  Future<List<Lancamento>> listarLancamentos() => _local.listarLancamentos();

  @override
  Future<void> salvarLancamento(Lancamento l) async {
    final uidAlvo = _uid;
    final mutacao = _local.salvarLancamento(l);
    _espelharApos(
      mutacao,
      (uid, _) => [_opSet(uid, 'lancamentos', l.data, l.toJson())],
      uidAlvo: uidAlvo,
    );
    await mutacao;
  }

  @override
  Future<bool> salvarLancamentoSeAusente(Lancamento l) async {
    final uidAlvo = _uid;
    final mutacao = _local.salvarLancamentoSeAusente(l);
    _espelharApos(
      mutacao,
      (uid, inseriu) => inseriu
          ? [_opSet(uid, 'lancamentos', l.data, l.toJson())]
          : const [],
      uidAlvo: uidAlvo,
    );
    return mutacao;
  }

  @override
  Future<void> excluirLancamento(String data) async {
    final uidAlvo = _uid;
    final mutacao = _local.excluirLancamento(data);
    _espelharApos(
      mutacao,
      (uid, _) => [_opExcluir(uid, 'lancamentos', data)],
      uidAlvo: uidAlvo,
    );
    await mutacao;
  }

  @override
  Future<ConfigMotorista> carregarConfig() => _local.carregarConfig();

  @override
  Future<void> salvarConfig(ConfigMotorista c) async {
    final uidAlvo = _uid;
    final mutacao = _local.salvarConfig(c);
    _espelharApos(
      mutacao,
      (uid, _) => [_opSet(uid, 'config', 'motorista', c.toJson())],
      uidAlvo: uidAlvo,
    );
    await mutacao;
  }

  @override
  Future<List<Corrida>> listarCorridas(String data) =>
      _local.listarCorridas(data);

  @override
  Future<List<Corrida>> listarTodasCorridas() => _local.listarTodasCorridas();

  @override
  Future<void> adicionarCorrida(Corrida c) async {
    final uidAlvo = _uid;
    final mutacao = _local.adicionarCorridaComLancamento(c);
    _espelharApos(
      mutacao,
      (uid, lancamento) => [
        _opSet(uid, 'corridas', _idDocumentoCorrida(c), c.toJson()),
        _opSet(uid, 'lancamentos', lancamento.data, lancamento.toJson()),
      ],
      uidAlvo: uidAlvo,
    );
    await mutacao;
  }

  @override
  Future<void> registrarCorridaAutomatica(Corrida c) async {
    final uidAlvo = _uid;
    final mutacao =
        _local.registrarCorridaAutomaticaComLancamento(c);
    _espelharApos(
      mutacao,
      // Os dois documentos refletem exatamente a mesma mutação local.
      // Não reler o lançamento na drenagem: a conta pode ter
      // mudado e o armazenamento local é compartilhado entre contas.
      // O payload congelado na operação é o que sobe, para o uid dono.
      (uid, lancamento) => [
        _opSet(uid, 'corridas', _idDocumentoCorrida(c), c.toJson()),
        _opSet(uid, 'lancamentos', lancamento.data, lancamento.toJson()),
      ],
      uidAlvo: uidAlvo,
    );
    await mutacao;
  }

  @override
  Future<void> excluirCorrida(Corrida c) async {
    final uidAlvo = _uid;
    // Resolve a identidade real dentro da operação reservada na fila,
    // evitando que uma troca de conta se intercale entre leitura, exclusão
    // local e enfileiramento da mutação remota.
    final mutacao = () async {
      final existentes = await _local.listarTodasCorridas();
      Corrida? removida;
      for (final atual in existentes) {
        final corresponde =
            (c.id.isNotEmpty && atual.id == c.id) ||
            (c.sessaoId.isNotEmpty && atual.sessaoId == c.sessaoId) ||
            atual.chaveDedupe == c.chaveDedupe;
        if (corresponde) {
          removida = atual;
          break;
        }
      }
      final corridaRemovida = removida;
      if (corridaRemovida == null) return null;
      final lancamento =
          await _local.excluirCorridaComLancamento(corridaRemovida);
      if (lancamento == null) return null;
      return (corrida: corridaRemovida, lancamento: lancamento);
    }();
    _espelharApos(
      mutacao,
      (uid, resultado) => resultado == null
          ? const []
          : [
              _opExcluir(
                uid,
                'corridas',
                _idDocumentoCorrida(resultado.corrida),
              ),
              _opSet(
                uid,
                'lancamentos',
                resultado.lancamento.data,
                resultado.lancamento.toJson(),
              ),
            ],
      uidAlvo: uidAlvo,
    );
    await mutacao;
  }

  @override
  Future<void> restaurarCorrida(Corrida c) async {
    final uidAlvo = _uid;
    final mutacao = _local.restaurarCorrida(c);
    _espelharApos(
      mutacao,
      (uid, _) => [
        _opSet(uid, 'corridas', _idDocumentoCorrida(c), c.toJson()),
      ],
      uidAlvo: uidAlvo,
    );
    await mutacao;
  }

  @override
  Future<bool> restaurarCorridaSeAusente(Corrida c) async {
    final uidAlvo = _uid;
    final mutacao = _local.restaurarCorridaSeAusente(c);
    _espelharApos(
      mutacao,
      (uid, inseriu) => inseriu
          ? [_opSet(uid, 'corridas', _idDocumentoCorrida(c), c.toJson())]
          : const [],
      uidAlvo: uidAlvo,
    );
    return mutacao;
  }

  @override
  Future<void> restaurarFechamento(FechamentoDia f) async {
    final uidAlvo = _uid;
    final mutacao = _local.restaurarFechamento(f);
    _espelharApos(
      mutacao,
      (uid, _) => [_opSet(uid, 'fechamentos', f.data, f.toJson())],
      uidAlvo: uidAlvo,
    );
    await mutacao;
  }

  @override
  Future<bool> restaurarFechamentoSeAusente(FechamentoDia f) async {
    final uidAlvo = _uid;
    final mutacao = _local.restaurarFechamentoSeAusente(f);
    _espelharApos(
      mutacao,
      (uid, inseriu) => inseriu
          ? [_opSet(uid, 'fechamentos', f.data, f.toJson())]
          : const [],
      uidAlvo: uidAlvo,
    );
    return mutacao;
  }

  @override
  Future<FechamentoDia?> fecharDia(String data, double kmFinal) async {
    final uidAlvo = _uid;
    final mutacao =
        _local.fecharDiaComLancamento(data, kmFinal);
    _espelharApos(
      mutacao,
      (uid, resultado) {
        if (resultado == null) return const [];
        final lancamento = resultado.lancamento;
        return [
          _opSet(uid, 'fechamentos', data, resultado.fechamento.toJson()),
          if (lancamento != null)
            _opSet(uid, 'lancamentos', data, lancamento.toJson()),
        ];
      },
      uidAlvo: uidAlvo,
    );
    return (await mutacao)?.fechamento;
  }

  @override
  Future<List<FechamentoDia>> listarFechamentos() => _local.listarFechamentos();

  @override
  Future<List<ResumoMensalImportado>> listarResumosImportados() =>
      _local.listarResumosImportados();

  @override
  Future<List<RegistroImportacao>> listarRegistrosImportacao() =>
      _local.listarRegistrosImportacao();

  /// Payload pendente de corrida/dia importado do retroativo?
  bool _payloadImportado(Map<String, dynamic> dados) {
    if (dados['importada'] == true) return true;
    final origem = dados['origemImportada'];
    return origem is String && origem.isNotEmpty;
  }

  /// A-03: prepara a caixa para a remoção do retroativo, na
  /// fila de registro (ordem das escritas preservada):
  /// - operação com payload importado é expurgada — drenar
  ///   depois da limpeza ressuscitaria o que foi removido;
  /// - lançamento pendente é reconciliado com o estado local
  ///   atual, porque o dia é agregado: payload de antes da
  ///   remoção carrega bruto importado mesmo sem a marca
  ///   `origemImportada` (dia restaurado). Dia que não existe
  ///   mais no local vira exclusão pendente.
  /// Escrita registrada depois deste preparo já nasce do estado
  /// local pós-remoção e não precisa de reconciliação.
  /// Expurga as pendências de um uid na fila de registro, na
  /// posição desta chamada: escrita registrada antes é
  /// expurgada, escrita chamada depois é dado novo e fica.
  Future<void> _expurgarPendenciasDoUid(String uid) {
    return _enfileirarRegistro(() async {
      final caixa = await _garantirOutbox();
      if (caixa.removerOnde((op) => op.uid == uid) > 0) {
        await _persistirOutbox();
      }
    });
  }

  Future<void> _prepararOutboxParaRemocaoRetroativo(String uid) {
    return _enfileirarRegistro(() async {
      final caixa = await _garantirOutbox();
      var mudou =
          caixa.removerOnde(
            (op) => op.uid == uid && _payloadImportado(op.dados),
          ) >
          0;
      final diasPendentes = caixa.operacoes
          .where(
            (op) =>
                op.uid == uid &&
                op.colecao == 'lancamentos' &&
                !op.excluir,
          )
          .map((op) => op.documento)
          .toSet();
      if (diasPendentes.isNotEmpty) {
        final locais = await _local.listarLancamentos();
        final porData = {for (final l in locais) l.data: l};
        caixa.substituirPayloads(uid, 'lancamentos', {
          for (final dia in diasPendentes) dia: porData[dia]?.toJson(),
        });
        mudou = true;
      }
      if (mudou) await _persistirOutbox();
    });
  }

  /// Apaga da nuvem tudo que é importado (corridas importadas,
  /// dias reconstruídos, resumos, registros) e grava o
  /// tombstone. Dia restaurado (km/despesas manuais) é regravado
  /// sem a parte importada. Devolve false sem login/rede.
  Future<bool> _limparImportadoNaNuvem() =>
      _limparImportadoNaNuvemParaUid(_uid);

  Future<bool> _limparImportadoNaNuvemParaUid(String? uidAlvo) =>
      _enfileirarNuvem(() async {
        final ok = await _limparImportadoNaNuvemInterno(uidAlvo);
        if (!ok) {
          throw StateError('Remoção do retroativo não foi concluída.');
        }
      }).then((_) => true).catchError((Object e) {
        debugPrint('Firebase: remoção do retroativo pendente ($e)');
        return false;
      });

  Future<bool> _limparImportadoNaNuvemInterno(
    String? uidAlvo, {
    bool duranteMigracao = false,
  }) async {
    final raiz = _raizDoUid(uidAlvo);
    if (raiz == null) return false;
    if (!duranteMigracao && !await _podeEspelharPara(uidAlvo)) {
      debugPrint(
        'Firebase: remoção remota bloqueada; a conta autenticada não '
        'é proprietária do conjunto local sincronizado.',
      );
      return false;
    }
    // A caixa para de dever o estado pré-remoção antes de a
    // nuvem ser limpa; se o preparo falhar, a limpeza espera a
    // próxima tentativa em vez de deixar operação pendente
    // ressuscitar importado depois.
    try {
      await _prepararOutboxParaRemocaoRetroativo(uidAlvo!);
    } catch (e) {
      debugPrint('Firebase: preparo do outbox p/ retroativo falhou ($e)');
      return false;
    }
    try {
      // Corridas importadas e dias reconstruídos: pelo conteúdo
      // da nuvem, não só pelo que o local conhece.
      final corridasSnap = await raiz
          .collection('corridas')
          .get()
          .timeout(_timeoutOperacaoNuvem);
      final lancSnap = await raiz
          .collection('lancamentos')
          .get()
          .timeout(_timeoutOperacaoNuvem);
      final corridasNuvem = corridasSnap.docs
          .map((d) => Corrida.fromJson(d.data()))
          .toList();
      final lancNuvem = lancSnap.docs
          .map((d) => Lancamento.fromJson(d.data()))
          .toList();
      final plano = planejarRemocaoRetroativo(lancNuvem, corridasNuvem);
      var batch = _db.batch();
      var operacoesNoLote = 0;
      Future<void> confirmarLote() async {
        if (operacoesNoLote == 0) return;
        await batch.commit().timeout(_timeoutOperacaoNuvem);
        batch = _db.batch();
        operacoesNoLote = 0;
      }

      // Firestore limita WriteBatch a 500 operações. Mantemos margem
      // e confirmamos lotes menores; a operação é idempotente para retry.
      for (final doc in corridasSnap.docs) {
        if (doc.data()['importada'] == true) {
          batch.delete(doc.reference);
          operacoesNoLote++;
          if (operacoesNoLote >= 450) await confirmarLote();
        }
      }
      for (final data in plano.datasRemovidas) {
        batch.delete(raiz.collection('lancamentos').doc(data));
        operacoesNoLote++;
        if (operacoesNoLote >= 450) await confirmarLote();
      }
      for (final l in plano.lancamentosFinais.where(
        (l) => plano.datasRestauradas.contains(l.data),
      )) {
        batch.set(raiz.collection('lancamentos').doc(l.data), l.toJson());
        operacoesNoLote++;
        if (operacoesNoLote >= 450) await confirmarLote();
      }
      for (final colecao in _colecoesLegadasImportacao) {
        // Fora das regras = permission-denied = nada a limpar;
        // não pode derrubar a limpeza nem a restauração atrás dela.
        final snap = await _listarColecaoLegada(raiz, colecao);
        if (snap == null) continue;
        for (final doc in snap.docs) {
          batch.delete(doc.reference);
          operacoesNoLote++;
          if (operacoesNoLote >= 450) await confirmarLote();
        }
      }
      batch.set(raiz.collection('config').doc('remocaoRetroativo'), {
        'removidoEmMs': DateTime.now().millisecondsSinceEpoch,
      });
      operacoesNoLote++;
      await confirmarLote();
      return true;
    } catch (e) {
      debugPrint('Firebase: remoção do retroativo pendente ($e)');
      return false;
    }
  }

  @override
  Future<ResultadoRemocaoRetroativo> removerRetroativoImportado() async {
    final uidAlvo = _uid;
    final localFuture = _local.removerRetroativoImportado();
    // Reserva a posição remota antes de outras mutações poderem enfileirar
    // sets. A limpeza só começa depois do commit local.
    final nuvemFuture = _enfileirarNuvem(() async {
      await localFuture;
      final ok = await _limparImportadoNaNuvemInterno(uidAlvo);
      if (!ok) {
        throw StateError('Remoção do retroativo não foi concluída.');
      }
    });
    final local = await localFuture;
    var nuvemOk = true;
    try {
      await nuvemFuture;
    } catch (e) {
      nuvemOk = false;
      debugPrint('Firebase: remoção do retroativo pendente ($e)');
    }
    return ResultadoRemocaoRetroativo(
      corridasRemovidas: local.corridasRemovidas,
      diasRemovidos: local.diasRemovidos,
      diasRestaurados: local.diasRestaurados,
      resumosRemovidos: local.resumosRemovidos,
      registrosRemovidos: local.registrosRemovidos,
      diasBonusNaoRestauravel: local.diasBonusNaoRestauravel,
      faturamentoRemovido: local.faturamentoRemovido,
      sincronizadoNuvem: nuvemOk,
    );
  }

  @override
  Future<bool> sincronizarRemocaoRetroativo() => _limparImportadoNaNuvem();

  @override
  Future<void> limparTodosDados() async {
    final uidAlvo = _uid;
    final localFuture = _local.limparTodosDados();
    // A-03: expurga as pendências deste uid na fila de registro,
    // na posição desta chamada: escrita chamada antes registra
    // primeiro e é expurgada; escrita chamada depois é dado novo
    // e fica. Sem o expurgo, a drenagem posterior à limpeza
    // ressuscitaria na nuvem o que acabou de ser apagado. Só
    // expurga após a limpeza local confirmar; se ela falhar, as
    // pendências continuam devendo o espelho. Pendência de outra
    // conta não é tocada (nunca sobe nesta conta; espera a dona).
    final purga = _enfileirarRegistro(() async {
      await localFuture;
      if (uidAlvo == null) return;
      final caixa = await _garantirOutbox();
      if (caixa.removerOnde((op) => op.uid == uidAlvo) > 0) {
        await _persistirOutbox();
      }
    });
    // Reserva a ordem remota antes de uma nova mutação local poder enfileirar
    // um set. O delete aguarda a limpeza local para não apagar dados remotos
    // se a persistência local falhar. Drenagem na fila antes desta
    // limpeza sobe o que devia e é apagada junto; drenagem depois
    // encontra a caixa já expurgada.
    final nuvemFuture = _enfileirarNuvem(() async {
      await localFuture;
      await purga;
      final raiz = _raizDoUid(uidAlvo);
      if (raiz == null) return;
      if (!await _podeEspelharPara(uidAlvo)) {
        debugPrint(
          'Firebase: limpeza remota bloqueada; a conta autenticada não '
          'é proprietária do conjunto local sincronizado.',
        );
        return;
      }
      // A limpeza entra na mesma fila de sets/deletes para não deixar
      // uma escrita antiga recriar documentos depois da exclusão.
      try {
        for (final colecao in [
          'lancamentos',
          'corridas',
          'fechamentos',
          ..._colecoesLegadasImportacao,
        ]) {
          // Coleção legada fora das regras (permission-denied)
          // é nada-a-limpar, não falha da limpeza inteira;
          // nas coleções vigentes, negado continua sendo erro.
          final snap = _colecoesLegadasImportacao.contains(colecao)
              ? await _listarColecaoLegada(raiz, colecao)
              : await raiz
                    .collection(colecao)
                    .get()
                    .timeout(_timeoutOperacaoNuvem);
          if (snap == null || snap.docs.isEmpty) continue;
          // Firestore aceita no máximo 500 operações por WriteBatch.
          for (var inicio = 0; inicio < snap.docs.length; inicio += 450) {
            final batch = _db.batch();
            final fim = (inicio + 450).clamp(0, snap.docs.length);
            for (final doc in snap.docs.sublist(inicio, fim)) {
              batch.delete(doc.reference);
            }
            await batch.commit().timeout(_timeoutOperacaoNuvem);
          }
        }
      } catch (e) {
        // O armazenamento local já foi limpo, mas não podemos informar
        // sucesso integral quando ainda pode haver dados remotos.
        // Propaga o erro ao chamador; a fila continua utilizável para
        // operações posteriores e uma nova tentativa pode concluir a limpeza.
        debugPrint('Firebase: falha ao limpar dados na nuvem ($e)');
        rethrow;
      }
    });
    await nuvemFuture;
  }
}
