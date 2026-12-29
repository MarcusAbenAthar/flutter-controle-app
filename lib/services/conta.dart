import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';

import 'firebase_repository.dart';

/// Conta do motorista (Firebase Auth, e-mail/senha).
///
/// Login é OPCIONAL: sem conta, o app funciona local/anônimo como
/// sempre. Criar conta estando anônimo VINCULA o usuário atual
/// (`linkWithCredential`): mesmo uid, nenhum dado se perde. Entrar
/// numa conta existente só migra o histórico local quando o UID
/// proprietário coincide e não há conflito remoto; caso contrário,
/// a sincronização é bloqueada sem sobrescrever dados. Sair volta
/// para anônimo (se ativado no console) sem apagar nada do aparelho.
///
/// Pré-requisito no console do Firebase: Authentication → Método de
/// login → ativar "E-mail/senha" (e "Anônimo"). Para o login com
/// Google (v11): ativar também o provedor "Google", registrar o
/// SHA-1 do app nas configurações do projeto e baixar o
/// google-services.json novo (ele passa a trazer o cliente OAuth
/// web). Sem isso, os métodos abaixo devolvem erro em português
/// explicando, sem travar o app.
class ContaException implements Exception {
  final String mensagem;
  const ContaException(this.mensagem);
  @override
  String toString() => mensagem;
}

/// A conta Google escolhida já pertence a outra conta do app.
/// Nada foi alterado nem apagado: a tela pergunta se o motorista
/// quer entrar naquela conta existente (confirmação explícita) ou
/// ficar como está. A credencial fica guardada só em memória.
class ContaGoogleExistenteException extends ContaException {
  final AuthCredential credencial;
  final String emailGoogle;
  ContaGoogleExistenteException(this.credencial, this.emailGoogle)
      : super('Esta conta Google já está vinculada a outra conta '
            'do app. Nada foi apagado.');
}

class EstadoConta {
  final bool firebasePronto;
  final bool logado;
  final bool anonimo;
  final String email;

  /// v78: nome da conta (Google) para carimbar o feedback
  /// central. Só nome e e-mail — foto nunca é lida nem enviada.
  final String nome;
  final String uid;
  final bool comGoogle;
  final bool emailVerificado;
  final bool sincronizacaoBloqueada;
  const EstadoConta({
    required this.firebasePronto,
    required this.logado,
    required this.anonimo,
    required this.email,
    this.nome = '',
    this.uid = '',
    this.comGoogle = false,
    this.emailVerificado = false,
    this.sincronizacaoBloqueada = false,
  });

  String get descricao {
    if (!firebasePronto) {
      return 'Firebase indisponível neste aparelho agora. '
          'O app funciona local normalmente.';
    }
    if (logado && !anonimo) {
      if (sincronizacaoBloqueada) {
        return 'Logado como $email, mas a sincronização está bloqueada: '
            'os dados locais não foram comprovados como pertencentes a esta '
            'conta ou a conta já possui dados conflitantes. Nada foi '
            'sobrescrito; os dados permanecem neste aparelho.';
      }
      return 'Logado como $email'
          '${comGoogle ? ' (com Google)' : ''}. Dados sincronizando.';
    }
    if (logado && anonimo) {
      if (sincronizacaoBloqueada) {
        return 'Sessão anônima sem sincronização: os dados locais estão '
            'vinculados a outra conta ou ainda não têm proprietário '
            'comprovado. Entre na conta proprietária para sincronizar.';
      }
      return 'Sem conta (anônimo). Crie uma conta para não perder os '
          'dados ao trocar de celular.';
    }
    return 'Sem login. O app funciona local; crie uma conta ou entre '
        'para sincronizar.';
  }
}

/// Mensagem amigável para cada código de erro do Firebase Auth.
String mensagemErroConta(String codigo) => switch (codigo) {
      'invalid-email' => 'E-mail inválido. Confira e tente de novo.',
      'weak-password' => 'Senha fraca: use pelo menos 6 caracteres.',
      'email-already-in-use' =>
        'Este e-mail já tem conta. Toque em "Entrar" em vez de criar.',
      'credential-already-in-use' || 'provider-already-linked' =>
        'Este e-mail já tem conta. Toque em "Entrar" em vez de criar.',
      'wrong-password' || 'invalid-credential' || 'user-not-found' =>
        'E-mail ou senha incorretos.',
      'user-disabled' => 'Esta conta foi desativada.',
      'operation-not-allowed' =>
        'Este método de login ainda não foi ativado no console do '
            'Firebase (Authentication → Método de login). Ative '
            'E-mail/senha e/ou Google por lá e tente de novo.',
      'network-request-failed' =>
        'Sem conexão com o Firebase. Confira a internet e tente de novo.',
      'too-many-requests' =>
        'Muitas tentativas. Espere um pouco e tente de novo.',
      'requires-recent-login' =>
        'Por segurança, saia e entre de novo para fazer isso.',
      _ => 'Não consegui completar agora ($codigo). Tente de novo.',
    };

class ServicoConta {
  FirebaseAuth? get _auth {
    try {
      if (Firebase.apps.isEmpty) return null;
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  Future<FirebaseAuth> _authPronto() async {
    var auth = _auth;
    if (auth == null) {
      try {
        await Firebase.initializeApp()
            .timeout(const Duration(seconds: 10));
      } catch (_) {
        throw const ContaException(
            'Firebase indisponível agora. Confira a conexão e tente de novo.');
      }
      auth = _auth;
      if (auth == null) {
        throw const ContaException(
            'Firebase indisponível agora. Confira a conexão e tente de novo.');
      }
    }
    return auth;
  }

  EstadoConta estado() {
    final auth = _auth;
    if (auth == null) {
      return const EstadoConta(
          firebasePronto: false, logado: false, anonimo: false, email: '');
    }
    final user = auth.currentUser;
    return EstadoConta(
      firebasePronto: true,
      logado: user != null,
      anonimo: user?.isAnonymous ?? false,
      email: user?.email ?? '',
      nome: user?.displayName ?? '',
      uid: user?.uid ?? '',
      comGoogle: user?.providerData
              .any((p) => p.providerId == 'google.com') ??
          false,
      emailVerificado: user?.emailVerified ?? false,
      sincronizacaoBloqueada: firestoreRepo?.sincronizacaoBloqueada ?? false,
    );
  }

  void _validar(String email, String senha) {
    if (!email.contains('@') || !email.contains('.')) {
      throw const ContaException('Digite um e-mail válido.');
    }
    if (senha.length < 6) {
      throw const ContaException('Senha precisa de pelo menos 6 caracteres.');
    }
  }

  Future<T> _executar<T>(Future<T> Function() acao) async {
    try {
      // Não aplicar Future.timeout a mutações de autenticação: o timeout
      // não cancela a chamada nativa. Ela poderia concluir depois de a UI
      // reportar falha, alterando currentUser sem atualizar o UID do
      // FirestoreRepository. O SDK devolve seus próprios erros de rede.
      return await acao();
    } on FirebaseAuthException catch (e) {
      throw ContaException(mensagemErroConta(e.code));
    } on ContaException {
      rethrow;
    } catch (_) {
      throw const ContaException(
          'Sem conexão com o Firebase. Confira a internet e tente de novo.');
    }
  }

  /// Cria conta vinculando o usuário anônimo atual (mesmo uid, dados
  /// preservados). Sem usuário atual, cria conta nova.
  Future<void> criarConta(String email, String senha) async {
    email = email.trim();
    _validar(email, senha);
    final auth = await _authPronto();
    final credencial =
        EmailAuthProvider.credential(email: email, password: senha);
    final atual = auth.currentUser;
    final user = await _executar(() async {
      if (atual != null && atual.isAnonymous) {
        return (await atual.linkWithCredential(credencial)).user;
      }
      return (await auth.createUserWithEmailAndPassword(
              email: email, password: senha))
          .user;
    });
    await firestoreRepo?.trocarUsuario(user?.uid);
  }

  /// Entra numa conta existente. O histórico local só é migrado quando
  /// sua propriedade está comprovada e a conta remota não tem conflitos;
  /// se o local estiver vazio, restaura o que a conta tem na nuvem.
  Future<void> entrar(String email, String senha) async {
    email = email.trim();
    _validar(email, senha);
    final auth = await _authPronto();
    final user = await _executar(() async =>
        (await auth.signInWithEmailAndPassword(email: email, password: senha))
            .user);
    await firestoreRepo?.trocarUsuario(user?.uid);
  }

  Future<void> recuperarSenha(String email) async {
    email = email.trim();
    if (!email.contains('@')) {
      throw const ContaException('Digite seu e-mail para recuperar a senha.');
    }
    final auth = await _authPronto();
    await _executar(() => auth.sendPasswordResetEmail(email: email));
  }

  static const _canalGoogle =
      MethodChannel('br.com.marcusaben.controle/google_login');

  /// Entra com Google vinculando a credencial ao usuário atual
  /// (anônimo ou e-mail/senha): mesmo uid, nenhum dado local ou do
  /// Firestore se perde. Sem usuário atual, entra direto com a
  /// conta Google. Se a conta Google já pertencer a outra conta do
  /// app, lança [ContaGoogleExistenteException] sem alterar nada —
  /// entrar naquela conta exige confirmação explícita na tela
  /// ([entrarNaContaGoogleExistente]).
  Future<void> entrarComGoogle() async {
    final auth = await _authPronto();
    final Map<dynamic, dynamic> dados;
    try {
      final resultado = await _canalGoogle
          .invokeMethod<Map<dynamic, dynamic>>('entrarComGoogle')
          .timeout(const Duration(minutes: 2));
      if (resultado == null) {
        throw const ContaException(
            'Não consegui entrar com o Google agora. Tente de novo.');
      }
      dados = resultado;
    } on PlatformException catch (e) {
      throw ContaException(
          e.message ?? 'Não consegui entrar com o Google agora.');
    }
    final idToken = dados['idToken'] as String? ?? '';
    if (idToken.isEmpty) {
      throw const ContaException(
          'O Google não devolveu uma credencial válida. Tente de novo.');
    }
    final credencial = GoogleAuthProvider.credential(idToken: idToken);
    final atual = auth.currentUser;
    if (atual != null &&
        atual.providerData.any((p) => p.providerId == 'google.com')) {
      throw const ContaException(
          'Sua conta já está vinculada ao Google.');
    }
    try {
      final user = await _executar(() async {
        if (atual != null) {
          return (await atual.linkWithCredential(credencial)).user;
        }
        return (await auth.signInWithCredential(credencial)).user;
      });
      await firestoreRepo?.trocarUsuario(user?.uid);
    } on ContaException catch (e) {
      // _executar traduz o código; aqui precisamos distinguir
      // "já existe" para a tela perguntar antes de trocar de conta.
      if (e.mensagem.contains('já tem conta') ||
          e.mensagem.contains('já está vinculada')) {
        throw ContaGoogleExistenteException(
            credencial, dados['email'] as String? ?? '');
      }
      rethrow;
    }
  }

  /// Confirmação explícita da tela: entra na conta que já tinha
  /// este Google. A migração local segue as mesmas verificações de
  /// propriedade e conflito do login com e-mail/senha; nada do aparelho é apagado.
  Future<void> entrarNaContaGoogleExistente(
      ContaGoogleExistenteException pendente) async {
    final auth = await _authPronto();
    final user = await _executar(() async =>
        (await auth.signInWithCredential(pendente.credencial)).user);
    await firestoreRepo?.trocarUsuario(user?.uid);
  }

  /// Sai da conta sem apagar dados do aparelho. Volta para anônimo se
  /// estiver ativado no console; senão, espelhamento desliga até o
  /// próximo login.
  Future<void> sair() async {
    final auth = await _authPronto();
    await _executar(() => auth.signOut());
    // Desvincula o UID anterior imediatamente após o signOut. Se a
    // criação do anônimo falhar/demorar, novas gravações locais não
    // podem continuar sendo espelhadas para a conta da qual saiu.
    await firestoreRepo?.trocarUsuario(null, migrar: false);
    String? uid;
    try {
      final anonimo = await auth.signInAnonymously();
      uid = anonimo.user?.uid;
    } catch (_) {
      uid = null;
    }
    // Não migra o histórico para o novo anônimo: ele fica local e
    // volta a sincronizar quando entrar na conta de novo.
    await firestoreRepo?.trocarUsuario(uid, migrar: false);
  }
}
