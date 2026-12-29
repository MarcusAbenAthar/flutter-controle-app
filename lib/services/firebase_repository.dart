import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/lancamento.dart';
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
///   o local e depois é espelhada no Firestore (fire-and-forget, com
///   erro engolido). Leitura é sempre local.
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
///   comprovado e o destino remoto está vazio. Conta divergente, dados
///   legados sem proprietário ou destino preenchido bloqueiam o espelho.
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
class FirestoreRepository implements ControleRepository {
  final LocalRepository _local;
  final FirebaseFirestore _db;
  String? _uid;
  bool _sincronizacaoBloqueada = false;

  bool get sincronizacaoBloqueada => _sincronizacaoBloqueada;

  FirestoreRepository(this._local, this._db, this._uid);

  // Toda mutação remota passa por uma fila única. Sem isso, um set antigo
  // pode terminar depois de um set/delete mais recente e ressuscitar estado.
  Future<void> _filaNuvem = Future.value();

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

  String? get uid => _uid;

  String _idDocumentoCorrida(Corrida corrida) =>
      corrida.id.isNotEmpty
          ? corrida.id
          : corrida.sessaoId.isNotEmpty
              ? corrida.sessaoId
              : corrida.chaveDedupe;


  /// Login mudou (entrou, vinculou, saiu): passa a espelhar para o novo
  /// uid. Só migra dados locais quando o UID proprietário coincide e
  /// o destino remoto não contém dados; se o local estiver vazio,
  /// restaura a conta de destino. Falhas deixam o espelhamento bloqueado.
  Future<void> trocarUsuario(String? novoUid, {bool migrar = true}) {
    // Atualiza a identidade ativa imediatamente após a mudança confirmada
    // pelo Firebase Auth. Operações remotas já enfileiradas mantêm o UID
    // capturado; novas mutações passam a capturar o novo UID e entram depois
    // desta transição na mesma fila remota.
    _uid = novoUid;
    _sincronizacaoBloqueada = false;
    return _enfileirarNuvem(() async {
      if (novoUid == null) return;
      if (!migrar) {
        _sincronizacaoBloqueada = !await _podeEspelharPara(novoUid);
        return;
      }
      try {
        await _restaurarSeLocalVazioInterno(uidAlvo: novoUid);
        _sincronizacaoBloqueada = false;
      } catch (e) {
        _sincronizacaoBloqueada = true;
        debugPrint('Firebase: sincronização bloqueada após login ($e)');
      }
    });
  }

  /// Enfileira a escrita na nuvem sem bloquear a interface. A fila é
  /// serializada nesta instância; a operação ainda não é durável após
  /// encerramento do processo.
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
    await _db.runTransaction((transacao) async {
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
    });
  }

  /// Reserva a posição na fila remota antes de a mutação local terminar.
  /// Isso preserva a ordem entre gravações e troca de conta. O resultado
  /// local é imutável e só é enviado depois que a gravação local conclui.
  void _espelharApos<T>(
    Future<T> mutacao,
    Future<void> Function(
      DocumentReference<Map<String, dynamic>> raiz,
      T resultado,
    ) escrita, {
    required String? uidAlvo,
  }) {
    unawaited(_enfileirarNuvem(() async {
      final resultado = await mutacao;
      final raiz = _raizDoUid(uidAlvo);
      if (raiz == null) return;
      if (!await _podeEspelharPara(uidAlvo)) {
        debugPrint(
          'Firebase: espelhamento bloqueado; propriedade/migração '
          'local não corresponde ao UID de destino.',
        );
        return;
      }
      await escrita(raiz, resultado);
    }).catchError((Object e) {
      debugPrint('Firebase: espelhamento ignorado ($e)');
    }));
  }

  /// Se o local estiver vazio, baixa o snapshot deste UID. Se houver
  /// dados locais, exige proprietário correspondente e destino remoto
  /// vazio antes de migrar; conflitos não são resolvidos por sobrescrita.
  Future<void> restaurarSeLocalVazio() {
    final uidAlvo = _uid;
    return _enfileirarNuvem(() async {
      try {
        await _restaurarSeLocalVazioInterno(uidAlvo: uidAlvo);
        _sincronizacaoBloqueada = false;
      } catch (_) {
        _sincronizacaoBloqueada = true;
        rethrow;
      }
    });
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
        await raiz
            .collection('corridas')
            .doc(_idDocumentoCorrida(c));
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
    final snap = await raiz.collection('lancamentos').get();
    final lancamentosNuvem = snap.docs
        .map((doc) => Lancamento.fromJson(doc.data()))
        .where((l) => !retroativoRemovido || !l.importado)
        .toList();
    final configDoc = await raiz.collection('config').doc('motorista').get();
    final configNuvem = configDoc.exists && configDoc.data() != null
        ? ConfigMotorista.fromJson(configDoc.data()!)
        : null;
    final fechSnap = await raiz.collection('fechamentos').get();
    final fechamentosNuvem = fechSnap.docs
        .map((d) => FechamentoDia.fromJson(d.data()))
        .toList();
    final corridasSnap = await raiz.collection('corridas').get();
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
  }

  @override
  Future<SnapshotControle> obterSnapshot() => _local.obterSnapshot();

  @override
  Future<List<Lancamento>> listarLancamentos() => _local.listarLancamentos();

  @override
  Future<void> salvarLancamento(Lancamento l) async {
    final uidAlvo = _uid;
    final mutacao = _local.salvarLancamento(l);
    _espelharApos(mutacao,
        (raiz, _) => raiz.collection('lancamentos')
            .doc(l.data).set(l.toJson()),
        uidAlvo: uidAlvo);
    await mutacao;
  }

  @override
  Future<bool> salvarLancamentoSeAusente(Lancamento l) async {
    final uidAlvo = _uid;
    final mutacao = _local.salvarLancamentoSeAusente(l);
    _espelharApos(mutacao, (raiz, inseriu) async {
      if (!inseriu) return;
      await raiz.collection('lancamentos')
          .doc(l.data).set(l.toJson());
    }, uidAlvo: uidAlvo);
    return mutacao;
  }

  @override
  Future<void> excluirLancamento(String data) async {
    final uidAlvo = _uid;
    final mutacao = _local.excluirLancamento(data);
    _espelharApos(mutacao,
        (raiz, _) => raiz.collection('lancamentos').doc(data).delete(),
        uidAlvo: uidAlvo);
    await mutacao;
  }

  @override
  Future<ConfigMotorista> carregarConfig() => _local.carregarConfig();

  @override
  Future<void> salvarConfig(ConfigMotorista c) async {
    final uidAlvo = _uid;
    final mutacao = _local.salvarConfig(c);
    _espelharApos(mutacao,
        (raiz, _) => raiz.collection('config')
            .doc('motorista').set(c.toJson()),
        uidAlvo: uidAlvo);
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
    _espelharApos(mutacao, (raiz, lancamento) async {
      await raiz.collection('corridas')
          .doc(_idDocumentoCorrida(c)).set(c.toJson());
      await raiz.collection('lancamentos')
          .doc(lancamento.data).set(lancamento.toJson());
    }, uidAlvo: uidAlvo);
    await mutacao;
  }

  @override
  Future<void> registrarCorridaAutomatica(Corrida c) async {
    final uidAlvo = _uid;
    final mutacao =
        _local.registrarCorridaAutomaticaComLancamento(c);
    _espelharApos(mutacao, (raiz, lancamento) async {
      // Os dois documentos refletem exatamente a mesma mutação local.
      // Não reler o lançamento dentro da fila remota: a conta pode ter
      // mudado e o armazenamento local é compartilhado entre contas.
      await raiz.collection('corridas')
          .doc(_idDocumentoCorrida(c)).set(c.toJson());
      await raiz.collection('lancamentos')
          .doc(lancamento.data).set(lancamento.toJson());
    }, uidAlvo: uidAlvo);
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
    _espelharApos(mutacao, (raiz, resultado) async {
      if (resultado == null) return;
      await raiz.collection('corridas')
          .doc(_idDocumentoCorrida(resultado.corrida)).delete();
      await raiz.collection('lancamentos')
          .doc(resultado.lancamento.data)
          .set(resultado.lancamento.toJson());
    }, uidAlvo: uidAlvo);
    await mutacao;
  }

  @override
  Future<void> restaurarCorrida(Corrida c) async {
    final uidAlvo = _uid;
    final mutacao = _local.restaurarCorrida(c);
    _espelharApos(mutacao, (raiz, _) => raiz.collection('corridas')
        .doc(_idDocumentoCorrida(c)).set(c.toJson()), uidAlvo: uidAlvo);
    await mutacao;
  }

  @override
  Future<bool> restaurarCorridaSeAusente(Corrida c) async {
    final uidAlvo = _uid;
    final mutacao = _local.restaurarCorridaSeAusente(c);
    _espelharApos(mutacao, (raiz, inseriu) async {
      if (!inseriu) return;
      await raiz.collection('corridas')
          .doc(_idDocumentoCorrida(c)).set(c.toJson());
    }, uidAlvo: uidAlvo);
    return mutacao;
  }

  @override
  Future<void> restaurarFechamento(FechamentoDia f) async {
    final uidAlvo = _uid;
    final mutacao = _local.restaurarFechamento(f);
    _espelharApos(mutacao, (raiz, _) =>
        raiz.collection('fechamentos').doc(f.data).set(f.toJson()),
        uidAlvo: uidAlvo);
    await mutacao;
  }

  @override
  Future<bool> restaurarFechamentoSeAusente(FechamentoDia f) async {
    final uidAlvo = _uid;
    final mutacao = _local.restaurarFechamentoSeAusente(f);
    _espelharApos(mutacao, (raiz, inseriu) async {
      if (!inseriu) return;
      await raiz.collection('fechamentos')
          .doc(f.data).set(f.toJson());
    }, uidAlvo: uidAlvo);
    return mutacao;
  }

  @override
  Future<FechamentoDia?> fecharDia(String data, double kmFinal) async {
    final uidAlvo = _uid;
    final mutacao =
        _local.fecharDiaComLancamento(data, kmFinal);
    _espelharApos(mutacao, (raiz, resultado) async {
      if (resultado == null) return;
      await raiz.collection('fechamentos')
          .doc(data).set(resultado.fechamento.toJson());
      final lancamento = resultado.lancamento;
      if (lancamento != null) {
        await raiz.collection('lancamentos')
            .doc(data).set(lancamento.toJson());
      }
    }, uidAlvo: uidAlvo);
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
    try {
      // Corridas importadas e dias reconstruídos: pelo conteúdo
      // da nuvem, não só pelo que o local conhece.
      final corridasSnap = await raiz
          .collection('corridas')
          .get()
          ;
      final lancSnap = await raiz
          .collection('lancamentos')
          .get()
          ;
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
        await batch.commit();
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
      for (final colecao in ['resumosImportados', 'registrosImportacao']) {
        final snap = await raiz
            .collection(colecao)
            .get()
            ;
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
    // Reserva a ordem remota antes de uma nova mutação local poder enfileirar
    // um set. O delete aguarda a limpeza local para não apagar dados remotos
    // se a persistência local falhar.
    final nuvemFuture = _enfileirarNuvem(() async {
      await localFuture;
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
          'resumosImportados',
          'registrosImportacao',
        ]) {
          final snap = await raiz
              .collection(colecao)
              .get()
              ;
          if (snap.docs.isEmpty) continue;
          // Firestore aceita no máximo 500 operações por WriteBatch.
          for (var inicio = 0; inicio < snap.docs.length; inicio += 450) {
            final batch = _db.batch();
            final fim = (inicio + 450).clamp(0, snap.docs.length);
            for (final doc in snap.docs.sublist(inicio, fim)) {
              batch.delete(doc.reference);
            }
            await batch.commit();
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
