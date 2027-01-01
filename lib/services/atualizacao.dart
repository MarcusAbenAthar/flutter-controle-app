import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/polimento.dart';
import 'firebase_repository.dart'
    show buscarAtualizacaoRemota, buscarAtualizacaoRemotaDetalhada;

/// Atualização automática (v24 manual; v41 automática de
/// verdade): o ponteiro é o documento Firestore
/// `configuracao/atualizacao` (leitura autenticada, escrita só
/// no console). Com a chave ligada (padrão), o app verifica ao
/// abrir/voltar e em segundo plano a cada ~6h (JobScheduler com
/// rede e bateria não baixa), baixa o APK sozinho, confere
/// SHA-256 e pacote/versão, e notifica "Atualização pronta —
/// toque pra instalar" somente sem corrida aberta. O que o
/// Android NÃO permite fora da Play Store/device owner é
/// instalar em silêncio: um toque abre o instalador e o sistema
/// pede a confirmação dele. A tela diz isso sem prometer o que
/// não dá. Hash divergente = arquivo apagado, nunca instala.
class AtualizacaoDisponivel {
  final int versionCode;
  final String versionName;
  final String url;
  final String sha256;
  const AtualizacaoDisponivel({
    required this.versionCode,
    required this.versionName,
    required this.url,
    required this.sha256,
  });
}

final _reSha256 = RegExp(r'^[0-9a-fA-F]{64}$');

/// Valida o documento remoto contra a versão instalada.
/// Devolve a atualização só se for maior, URL HTTPS e SHA-256
/// bem-formado; qualquer documento ausente/inválido = null.
AtualizacaoDisponivel? analisarDocumentoAtualizacao(
  Map<String, dynamic>? doc,
  int codigoAtual,
) {
  if (doc == null || doc.isEmpty) return null;
  final codigo = (doc['versionCode'] as num?)?.toInt();
  final nome = doc['versionName'];
  final url = doc['url'];
  final sha = doc['sha256'];
  if (codigo == null || codigo <= codigoAtual) return null;
  if (nome is! String || nome.trim().isEmpty) return null;
  if (url is! String) return null;
  final uri = Uri.tryParse(url.trim());
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
    return null;
  }
  if (sha is! String || !_reSha256.hasMatch(sha.trim())) return null;
  return AtualizacaoDisponivel(
    versionCode: codigo,
    versionName: nome.trim(),
    url: url.trim(),
    sha256: sha.trim().toLowerCase(),
  );
}

/// Hash conferido antes de instalar: divergente bloqueia.
bool hashConfere(String esperado, String calculado) =>
    esperado.trim().toLowerCase() == calculado.trim().toLowerCase() &&
    _reSha256.hasMatch(esperado.trim());

/// v41: baixa sozinho somente com a chave ligada e versão nova
/// válida. Chave desligada = nem verifica em segundo plano nem
/// baixa (o botão manual da Conta continua existindo).
bool deveBaixarAutomatico({
  required bool chaveLigada,
  required AtualizacaoDisponivel? atualizacao,
}) => chaveLigada && atualizacao != null;

/// v41: notificação "pronta" só sem corrida aberta. Com corrida
/// em andamento a pronta espera quieta; instalação nunca começa
/// sozinha, nem fora de corrida — sempre o toque dele.
/// Feedback 15 (31/12): comando MANUAL de atualizar nunca
/// fica refém de estado "em corrida" — ele pode estar falso/
/// preso (último sinal forte aceita/andamento dentro da
/// janela nativa de 90 min, sem encerrada vista). Quem tocou
/// no botão decidiu; só a NOTIFICAÇÃO automática de pronta
/// espera a corrida fechar (deveNotificarPronta).
bool comandoAtualizarManualLiberado({required bool corridaAberta}) =>
    true;

bool deveNotificarPronta({
  required bool chaveLigada,
  required int prontaCodigo,
  required int codigoInstalado,
  required bool corridaAberta,
}) => chaveLigada && prontaCodigo > codigoInstalado && !corridaAberta;

/// v41: depois de instalar, guiar religar a acessibilidade se o
/// Android desligou/derrubou o serviço na atualização. Só na
/// primeira abertura da versão nova e só se o monitoramento era
/// para estar ligado — quem desligou por escolha não é cobrado.
bool deveGuiarReligarAcessibilidade({
  required int codigoInstalado,
  required int ultimaVersaoVista,
  required bool servicoAtivo,
  required bool servicoSemSinal,
  required bool monitoramentoLigado,
}) =>
    ultimaVersaoVista > 0 &&
    codigoInstalado > ultimaVersaoVista &&
    monitoramentoLigado &&
    (!servicoAtivo || servicoSemSinal);

/// v46: notificação "Baixando atualização vX…" aparece com a
/// chave ligada e versão nova, mesmo com corrida aberta — ela
/// é silenciosa/prioridade baixa e não interrompe nada. Quem
/// espera a corrida fechar é só o aviso de pronta.
bool deveNotificarBaixando({
  required bool chaveLigada,
  required int codigoNovo,
  required int codigoInstalado,
}) => chaveLigada && codigoNovo > codigoInstalado;

/// v46: percentual do download; null = tamanho desconhecido
/// (barra indeterminada). Nunca passa de 100 nem fica negativo.
int? percentualDownload(int baixados, int total) {
  if (total <= 0 || baixados < 0) return null;
  final pct = (baixados * 100) ~/ total;
  return pct > 100 ? 100 : pct;
}

/// v46: progresso com moderação — atualiza a cada 2 pontos
/// percentuais ou 3 s com mudança, nunca a cada byte.
bool deveAtualizarProgresso({
  required int? ultimoPercentual,
  required int? novoPercentual,
  required Duration desdeUltima,
}) {
  if (novoPercentual == ultimoPercentual) return false;
  if (ultimoPercentual == null || novoPercentual == null) return true;
  if (novoPercentual - ultimoPercentual >= 2) return true;
  return desdeUltima >= const Duration(seconds: 3);
}

/// v46: o que acontece quando o download termina. Sucesso sem
/// corrida = pronta substitui a de baixando (mesmo ID);
/// sucesso com corrida = baixando some e pronta espera; falha
/// = silêncio + status na Conta (menos irritante dirigindo; a
/// próxima verificação tenta de novo sozinha); chave desligada
/// = nada.
String acaoAoTerminarDownload({
  required bool chaveLigada,
  required bool sucesso,
  required bool corridaAberta,
}) {
  if (!chaveLigada) return 'nada';
  if (!sucesso) return 'silencio-conta';
  return corridaAberta ? 'aguardar-corrida' : 'notificar-pronta';
}

/// v46: notificação de baixando presa (processo morreu no
/// meio) é limpa ao abrir se o registro passou de 30 min e
/// não há download vivo.
bool baixandoPresa({
  required int inicioMs,
  required int agoraMs,
  required bool baixandoAgora,
}) => inicioMs > 0 && !baixandoAgora && agoraMs - inicioMs > 30 * 60 * 1000;

/// v46: texto da Conta quando a última tentativa falhou.
/// Null = nada a mostrar (sucesso, sem atualização, throttle).
String? textoFalhaAtualizacao(
  String ultimoStatus, {
  bool temProntaOuBaixando = false,
}) {
  // v63: sucesso posterior limpa o erro residual da tela.
  if (temProntaOuBaixando) return null;
  if (ultimoStatus == 'hash-divergente' ||
      ultimoStatus == 'pacote-divergente') {
    return 'A última atualização baixada não conferiu e foi '
        'apagada. Nada foi instalado; tento de novo sozinho '
        'na próxima verificação.';
  }
  if (ultimoStatus.startsWith('erro')) {
    return 'Não consegui baixar a atualização da última vez. '
        'Tento de novo sozinho depois — você não precisa '
        'fazer nada.';
  }
  return null;
}

/// v48: estado do botão manual "Verificar atualização" na
/// Conta. O botão existia desde a v41, mas enterrado no cartão
/// do depurador e com mensagem que misturava "atualizado" com
/// "sem rede" — ele não achou/não confiou. Agora fica no topo
/// da seção de atualização, com estado sempre visível.
enum EstadoBotaoAtualizacao {
  inicial,
  verificando,
  atualizado,
  disponivel,
  baixando,
  pronta,
  erro,
}

/// Resultado de uma verificação manual: estado + a atualização
/// quando houver. Erro é erro — nunca disfarçado de atualizado.
class ResultadoVerificacaoManual {
  final EstadoBotaoAtualizacao estado;
  final AtualizacaoDisponivel? atualizacao;
  const ResultadoVerificacaoManual(this.estado, [this.atualizacao]);
}

/// v48: classifica o documento remoto pra verificação manual.
/// Falha de rede/servidor ou documento ausente/inválido = erro;
/// código menor ou igual ao instalado = atualizado; maior e
/// válido = disponível. Não olha chave automática nem
/// throttle: manual é manual.
ResultadoVerificacaoManual classificarVerificacaoManual({
  required Map<String, dynamic>? doc,
  required bool erroRede,
  required int codigoAtual,
}) {
  if (erroRede || doc == null || doc.isEmpty || codigoAtual <= 0) {
    return const ResultadoVerificacaoManual(EstadoBotaoAtualizacao.erro);
  }
  final codigo = (doc['versionCode'] as num?)?.toInt();
  if (codigo == null) {
    return const ResultadoVerificacaoManual(EstadoBotaoAtualizacao.erro);
  }
  if (codigo <= codigoAtual) {
    return const ResultadoVerificacaoManual(EstadoBotaoAtualizacao.atualizado);
  }
  final atualizacao = analisarDocumentoAtualizacao(doc, codigoAtual);
  if (atualizacao == null) {
    return const ResultadoVerificacaoManual(EstadoBotaoAtualizacao.erro);
  }
  return ResultadoVerificacaoManual(
    EstadoBotaoAtualizacao.disponivel,
    atualizacao,
  );
}

/// v48: texto de estado sob o botão manual, português simples,
/// sem código técnico.
String textoEstadoAtualizacaoManual(
  EstadoBotaoAtualizacao estado, {
  String versaoNova = '',
  int percentual = -1,
  bool corridaAberta = false,
}) {
  switch (estado) {
    case EstadoBotaoAtualizacao.inicial:
      return 'Toque para conferir agora se há versão nova. '
          'Funciona mesmo com a atualização automática desligada.';
    case EstadoBotaoAtualizacao.verificando:
      return 'Verificando se há versão nova…';
    case EstadoBotaoAtualizacao.atualizado:
      return 'Você está atualizado: esta é a versão mais recente.';
    case EstadoBotaoAtualizacao.disponivel:
      return corridaAberta
          ? 'Nova versão $versaoNova disponível. Você pode '
                'baixar e atualizar agora se quiser (o aviso '
                'automático espera a corrida fechar).'
          : 'Nova versão $versaoNova disponível. Toque para '
                'baixar; instalar pede seu toque e a confirmação '
                'do Android.';
    case EstadoBotaoAtualizacao.baixando:
      return percentual >= 0
          ? 'Baixando a versão $versaoNova… $percentual%'
          : 'Baixando a versão $versaoNova…';
    case EstadoBotaoAtualizacao.pronta:
      return corridaAberta
          ? 'Versão $versaoNova baixada e conferida. Toque para '
                'instalar quando quiser (o aviso automático espera '
                'a corrida fechar).'
          : 'Versão $versaoNova baixada e conferida. Um toque '
                'instala; o Android pede a confirmação final.';
    case EstadoBotaoAtualizacao.erro:
      return 'Não consegui verificar agora. Confira sua '
          'internet e toque em tentar de novo.';
  }
}

/// v48: rótulo do botão manual por estado.
String rotuloBotaoAtualizacaoManual(
  EstadoBotaoAtualizacao estado, {
  String versaoNova = '',
  int percentual = -1,
}) {
  switch (estado) {
    case EstadoBotaoAtualizacao.verificando:
      return 'Verificando…';
    case EstadoBotaoAtualizacao.disponivel:
      return 'Baixar versão $versaoNova';
    case EstadoBotaoAtualizacao.baixando:
      return percentual >= 0 ? 'Baixando… $percentual%' : 'Baixando…';
    case EstadoBotaoAtualizacao.pronta:
      return 'Instalar versão $versaoNova';
    case EstadoBotaoAtualizacao.erro:
      return 'Tentar de novo';
    case EstadoBotaoAtualizacao.inicial:
    case EstadoBotaoAtualizacao.atualizado:
      return 'Verificar atualização';
  }
}

/// v54: estado ÚNICO da seção "Atualização do app". Antes o
/// bloco manual (v48) e o bloco antigo do automático
/// renderizavam o mesmo estado ao mesmo tempo — dois botões
/// "Instalar versão X" e texto repetido (print do Marcus
/// 25/12). Agora um estado só decide texto e o único botão:
/// ação manual em andamento manda; senão, versão já baixada
/// pela automática vira "pronta" e download automático vira
/// "baixando", sem precisar tocar em verificar antes.
class EstadoUnicoAtualizacao {
  final EstadoBotaoAtualizacao estado;
  final String versaoNova;
  final int percentual;
  const EstadoUnicoAtualizacao(
    this.estado, {
    this.versaoNova = '',
    this.percentual = -1,
  });
}

EstadoUnicoAtualizacao estadoUnicoAtualizacao({
  required EstadoBotaoAtualizacao manual,
  required String versaoNovaManual,
  required int percentualManual,
  required EstadoAtualizacaoAutomatica automatica,
  required int codigoInstalado,
}) {
  if (manual == EstadoBotaoAtualizacao.verificando ||
      manual == EstadoBotaoAtualizacao.baixando) {
    return EstadoUnicoAtualizacao(
      manual,
      versaoNova: versaoNovaManual,
      percentual: percentualManual,
    );
  }
  if (automatica.prontaPara(codigoInstalado)) {
    return EstadoUnicoAtualizacao(
      EstadoBotaoAtualizacao.pronta,
      versaoNova: automatica.prontaNome,
    );
  }
  if (automatica.baixando) {
    return EstadoUnicoAtualizacao(
      EstadoBotaoAtualizacao.baixando,
      versaoNova: automatica.baixandoNome,
      percentual: automatica.baixandoPercentual,
    );
  }
  return EstadoUnicoAtualizacao(
    manual,
    versaoNova: versaoNovaManual,
    percentual: percentualManual,
  );
}

/// v63: um estado por vez. Erro de uma tentativa (manual ou
/// automática) não pode continuar na tela quando outra fonte
/// já baixou e conferiu a versão: pronta/baixando vence o erro
/// residual e a mensagem contraditória some. Sem pronta, o
/// erro aparece normalmente.
String? mensagemAposTentativaAtualizacao({
  required String status,
  required EstadoUnicoAtualizacao estadoApos,
}) {
  if (status == 'instalando' || status == 'baixando-fundo') {
    return null;
  }
  if (estadoApos.estado == EstadoBotaoAtualizacao.pronta ||
      estadoApos.estado == EstadoBotaoAtualizacao.baixando) {
    return null;
  }
  return mensagemDownloadManual(status);
}

/// v48: mensagem simples pro resultado do download manual.
/// Sem código técnico: o status nativo fica no log, não na tela.
String mensagemDownloadManual(String status) {
  if (status == 'sem-pronta') {
    return 'O arquivo baixado não está mais no aparelho. '
        'Toque em verificar atualização para baixar de novo.';
  }
  if (status == 'pacote-divergente') {
    return 'O arquivo baixado não é desta versão e foi '
        'descartado. Nada foi instalado; tente de novo.';
  }
  if (status == 'hash-divergente') {
    return 'O arquivo baixado não conferiu e foi apagado. '
        'Nada foi instalado; tente de novo mais tarde.';
  }
  if (status == 'sem-permissao') {
    return 'Libere "instalar apps desconhecidos" para o '
        'Controle e toque de novo.';
  }
  return 'Não consegui baixar a atualização. Confira sua '
      'internet e tente de novo — nada foi instalado.';
}

/// Estado da atualização automática vindo do nativo.
class EstadoAtualizacaoAutomatica {
  final bool ligada;
  final int prontaCodigo;
  final String prontaNome;
  final DateTime? ultimaVerificacao;
  final String ultimoStatus;
  final bool corridaAberta;
  final bool podeInstalar;

  /// v46: download automático em andamento agora (0 = nenhum).
  final int baixandoCodigo;
  final String baixandoNome;

  /// 0-100, ou -1 = tamanho desconhecido.
  final int baixandoPercentual;
  const EstadoAtualizacaoAutomatica({
    this.ligada = true,
    this.prontaCodigo = 0,
    this.prontaNome = '',
    this.ultimaVerificacao,
    this.ultimoStatus = '',
    this.corridaAberta = false,
    this.podeInstalar = true,
    this.baixandoCodigo = 0,
    this.baixandoNome = '',
    this.baixandoPercentual = -1,
  });

  bool get baixando => baixandoCodigo > 0;

  bool prontaPara(int codigoInstalado) => prontaCodigo > codigoInstalado;
}

EstadoAtualizacaoAutomatica estadoAutomaticaDeMapa(Map<String, dynamic>? m) {
  final ms = (m?['ultimaVerificacaoMs'] as num?)?.toInt() ?? 0;
  return EstadoAtualizacaoAutomatica(
    ligada: m?['ligada'] as bool? ?? true,
    prontaCodigo: (m?['prontaCodigo'] as num?)?.toInt() ?? 0,
    prontaNome: m?['prontaNome'] as String? ?? '',
    ultimaVerificacao: ms > 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null,
    ultimoStatus: m?['ultimoStatus'] as String? ?? '',
    corridaAberta: m?['corridaAberta'] as bool? ?? false,
    podeInstalar: m?['podeInstalar'] as bool? ?? true,
    baixandoCodigo: (m?['baixandoCodigo'] as num?)?.toInt() ?? 0,
    baixandoNome: m?['baixandoNome'] as String? ?? '',
    baixandoPercentual: (m?['baixandoPercentual'] as num?)?.toInt() ?? -1,
  );
}

class ServicoAtualizacao {
  static const _channel = MethodChannel(
    'br.com.marcusaben.controle/atualizacao',
  );

  Future<({int codigo, String nome})> versaoApp() async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>('versaoApp');
      return (
        codigo: (r?['versionCode'] as num?)?.toInt() ?? 0,
        nome: r?['versionName'] as String? ?? '',
      );
    } catch (_) {
      return (codigo: 0, nome: '');
    }
  }

  /// Null = sem atualização (ou sem documento/rede: silêncio).
  Future<AtualizacaoDisponivel?> verificar() async {
    final versao = await versaoApp();
    if (versao.codigo <= 0) return null;
    final doc = await buscarAtualizacaoRemota();
    return analisarDocumentoAtualizacao(doc, versao.codigo);
  }

  /// v48: verificação manual imediata. Ignora o throttle de
  /// 30 min e a chave de atualização automática de propósito:
  /// ele tocou, confere agora — mesmo com a automática
  /// desligada. Erro de rede vira estado de erro, nunca
  /// "atualizado".
  Future<ResultadoVerificacaoManual> verificarManual() async {
    final versao = await versaoApp();
    if (versao.codigo <= 0) {
      return const ResultadoVerificacaoManual(EstadoBotaoAtualizacao.erro);
    }
    final r = await buscarAtualizacaoRemotaDetalhada();
    return classificarVerificacaoManual(
      doc: r.doc,
      erroRede: r.erro,
      codigoAtual: versao.codigo,
    );
  }

  static const _progressoChannel = EventChannel(
    'br.com.marcusaben.controle/atualizacao_progresso',
  );

  /// Status nativo: 'instalando', 'sem-permissao',
  /// 'hash-divergente', 'url-invalida' ou 'erro: ...'. v46:
  /// [aoProgresso] recebe o percentual (0-100, -1 = tamanho
  /// desconhecido) durante o download manual, pra tela mostrar
  /// barra em vez de só girar.
  Future<String> baixarEInstalar(
    AtualizacaoDisponivel a, {
    void Function(int percentual)? aoProgresso,
  }) async {
    final assinatura = aoProgresso == null
        ? null
        : _progressoChannel.receiveBroadcastStream().listen((evento) {
            if (evento is num) aoProgresso(evento.toInt());
          }, onError: (_) {});
    try {
      return await _channel.invokeMethod<String>('baixarEInstalar', {
            'url': a.url,
            'sha256': a.sha256,
            'versionCode': a.versionCode,
            'versionName': a.versionName,
          }) ??
          'erro: sem resposta';
    } catch (e) {
      return 'erro: $e';
    } finally {
      await assinatura?.cancel();
    }
  }

  Future<void> abrirConfigInstalacao() async {
    try {
      await _channel.invokeMethod('abrirConfigInstalacao');
    } catch (_) {}
  }

  /// v41: estado da automática (chave, pronta baixada, última
  /// verificação, corrida aberta). Nunca lança.
  Future<EstadoAtualizacaoAutomatica> estadoAutomatica() async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>(
        'automaticaEstado',
      );
      return estadoAutomaticaDeMapa(r);
    } catch (_) {
      return const EstadoAtualizacaoAutomatica();
    }
  }

  /// Liga/desliga a automática (padrão ligado). Desligar cancela
  /// a verificação periódica e a notificação pronta.
  Future<EstadoAtualizacaoAutomatica> definirAutomatica(bool ligado) async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>(
        'automaticaDefinir',
        {'ligado': ligado},
      );
      return estadoAutomaticaDeMapa(r);
    } catch (_) {
      return EstadoAtualizacaoAutomatica(ligada: ligado);
    }
  }

  /// Verifica e baixa em segundo plano (nativo, com throttle de
  /// 30 min salvo [forcar]). Status texto do nativo; nunca lança.
  Future<String> verificarAutomatica({bool forcar = false}) async {
    try {
      return await _channel.invokeMethod<String>('verificarAutomatica', {
            'forcar': forcar,
          }) ??
          'erro: sem resposta';
    } catch (e) {
      return 'erro: $e';
    }
  }

  /// Notifica a pronta se não houver corrida aberta agora.
  Future<bool> tentarNotificarPronta() async {
    try {
      return await _channel.invokeMethod<bool>('tentarNotificarPronta') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Toque dele: reconfere hash/pacote da pronta e abre o
  /// instalador do sistema (a confirmação final é do Android).
  Future<String> instalarPronta() async {
    try {
      return await _channel.invokeMethod<String>('instalarPronta') ??
          'erro: sem resposta';
    } catch (e) {
      return 'erro: $e';
    }
  }
}

/// Aviso claro de instalação. Se a automática já baixou e
/// conferiu esta versão, o toque instala a pronta sem baixar de
/// novo; senão baixa agora. Nos dois casos o Android pede a
/// confirmação final — instalação silenciosa fora da Play
/// Store não existe, e o texto diz isso.
Future<void> mostrarDialogoAtualizacao(
  BuildContext context,
  AtualizacaoDisponivel atualizacao,
) async {
  final servico = ServicoAtualizacao();
  final estado = await servico.estadoAutomatica();
  final jaBaixada = estado.prontaCodigo == atualizacao.versionCode;
  if (!context.mounted) return;
  final baixar = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Atualização disponível'),
      content: Text(
        'Versão ${atualizacao.versionName} do Controle Diário '
        '${jaBaixada ? 'já foi baixada e conferida' : 'está pronta para baixar'}. '
        'Instalar agora? O Android vai pedir sua confirmação '
        '— fora da Play Store ele não deixa instalar em '
        'silêncio. Seus dados continuam no aparelho e você '
        'não precisa forçar a parada do app.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Depois'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(jaBaixada ? 'Instalar' : 'Baixar e instalar'),
        ),
      ],
    ),
  );
  if (baixar != true || !context.mounted) return;
  final progresso = ValueNotifier<int>(-1);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      content: ValueListenableBuilder<int>(
        valueListenable: progresso,
        builder: (_, pct, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircularProgressIndicator(),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    jaBaixada
                        ? 'Conferindo a atualização baixada…'
                        : pct >= 0
                        ? 'Baixando a atualização… $pct%'
                        : 'Baixando e conferindo a atualização…',
                  ),
                ),
              ],
            ),
            if (!jaBaixada) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(value: pct >= 0 ? pct / 100 : null),
            ],
          ],
        ),
      ),
    ),
  );
  final status = jaBaixada
      ? await servico.instalarPronta()
      : await servico.baixarEInstalar(
          atualizacao,
          aoProgresso: (pct) => progresso.value = pct,
        );
  progresso.dispose();
  if (!context.mounted) return;
  Navigator.pop(context); // fecha o progresso
  if (status == 'instalando') return; // instalador do Android assume
  if (status == 'baixando-fundo') {
    // v63: download segue em segundo plano mesmo trocando de
    // app; notificação avisa quando estiver pronta.
    mostrarAvisoSeguro(
      context,
      const SnackBar(
        content: Text(
          'Baixando em segundo plano — pode trocar de app. '
          'Aviso quando estiver pronta pra instalar.',
        ),
      ),
    );
    return;
  }
  if (status == 'sem-permissao') {
    final abrir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Permissão para instalar'),
        content: const Text(
          'O Android pede autorização para este app instalar '
          'atualizações ("instalar apps desconhecidos"). É só '
          'para atualizar o Controle Diário, e você confirma '
          'cada instalação. No Redmi 12: Configurações > Apps '
          '> Controle > Instalar apps desconhecidos > Permitir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Agora não'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Abrir configurações'),
          ),
        ],
      ),
    );
    if (abrir == true) await servico.abrirConfigInstalacao();
    return;
  }
  final mensagem = mensagemDownloadManual(status);
  if (context.mounted) {
    mostrarAvisoSeguro(context, SnackBar(content: Text(mensagem)));
  }
}
