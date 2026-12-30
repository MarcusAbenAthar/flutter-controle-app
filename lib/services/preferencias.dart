import 'dart:convert';

import 'package:flutter/services.dart';

/// Preferências simples do aparelho (mesmo canal nativo do
/// armazenamento local): confirmação falada da voz e o modo de tema
/// (sistema/claro/escuro). Não são dados do
/// motorista: não vão para o Firestore nem são apagadas pelo
/// "limpar todos os dados".
///
/// Exceção: a caixa de saída do Firestore (A-03, [outboxNuvem])
/// mora no mesmo canal porque é o armazenamento durável que o
/// app já tem, mas ela CONTÉM payloads do motorista aguardando
/// confirmação da nuvem. Quem expurga é o FirestoreRepository
/// (limpar dados/remoção do retroativo), nunca esta classe.
class Preferencias {
  static const _channel = MethodChannel('br.com.marcusaben.controle/storage');
  static const _kConfirmacaoFalada = 'voz_confirmacao_falada_v1';
  static const _kTemaModo = 'tema_modo_v1';
  static const _kTemaPaleta = 'tema_paleta_v1';
  static const _kAdaptacoes = 'adaptacoes_v1';
  static const _kGraficoTipo = 'grafico_tipo_v1';
  static const _kMetaDia = 'meta_dia_v1';
  static const _kLembreteAtivo = 'lembrete_ativo_v1';
  static const _kLembreteHora = 'lembrete_hora_v1';
  static const _kOnboarding = 'onboarding_concluido_v1';
  static const _kConfigExemplo = 'config_exemplo_v53';
  static const _kTextosCache = 'textos_cache_v1';
  static const _kFrasesNaoEntendidas = 'voz_frases_nao_entendidas_v1';
  static const _kRetroativoRemovido = 'retroativo_removido_v30';
  // v41: mesma chave que o nativo lê (JobScheduler/receiver).
  static const _kAtualizacaoAutomatica = 'atualizacao_automatica_v41';
  static const _kUltimaVersaoVista = 'ultima_versao_vista_v41';
  static const _kUidMigrado = 'firestore_uid_migrado_v56';
  static const _kUidDonoDados = 'firestore_uid_dono_dados_v1';
  static const _kChangelogVisto = 'changelog_ultimo_visto_v70';
  static const _kNivelCache = 'nivel_cache_v81';
  static const _kBolinha = 'bolinha_flutuante_v84';
  static const _kSemaforo = 'semaforo_corrida_v84';
  static const _kSemaforoLimiares = 'semaforo_limiares_v84';
  static const _kOutboxNuvem = 'outbox_nuvem_v1';
  // Mesma chave que o nativo lê (CorridaAccessibilityService):
  // localização precisa do leitor, opt-in, padrão desligada.
  static const _kLocalizacaoPrecisaLeitor = 'localizacao_precisa_leitor_v1';

  Future<String?> _get(String key) async {
    try {
      return await _channel.invokeMethod<String>('get', {'key': key});
    } catch (_) {
      return null;
    }
  }

  Future<void> _set(String key, String value) async {
    try {
      await _channel.invokeMethod('set', {'key': key, 'value': value});
    } catch (_) {
      // Preferência não salva não pode derrubar o app.
    }
  }

  /// O app repete o comando em voz antes de lançar? (padrão: sim)
  Future<bool> confirmacaoFalada() async =>
      (await _get(_kConfirmacaoFalada)) != '0';

  Future<void> salvarConfirmacaoFalada(bool valor) =>
      _set(_kConfirmacaoFalada, valor ? '1' : '0');

  /// Modo de tema: 'automatico' (padrão, por horário), 'claro' ou 'escuro'.
  Future<String> temaModo() async {
    final v = await _get(_kTemaModo);
    return (v == 'claro' || v == 'escuro') ? v! : 'automatico';
  }

  Future<void> salvarTemaModo(String modo) => _set(_kTemaModo, modo);

  /// Paleta curada escolhida (v36): id de PaletaTema.
  Future<String> temaPaleta() async => (await _get(_kTemaPaleta)) ?? 'padrao';

  Future<void> salvarTemaPaleta(String paleta) => _set(_kTemaPaleta, paleta);

  Future<String?> adaptacoes() => _get(_kAdaptacoes);

  Future<void> salvarAdaptacoes(String json) => _set(_kAdaptacoes, json);

  /// Tipo de gráfico preferido no app inteiro: 'barras' (padrão),
  /// 'pizza' (rosca) ou 'linha'.
  Future<String> graficoTipo() async {
    final v = await _get(_kGraficoTipo);
    return (v == 'pizza' || v == 'linha') ? v! : 'barras';
  }

  Future<void> salvarGraficoTipo(String tipo) => _set(_kGraficoTipo, tipo);

  /// Meta de líquido do dia em R$ (padrão R$ 600, editável).
  Future<double> metaDia() async =>
      double.tryParse((await _get(_kMetaDia)) ?? '') ?? 600;

  Future<void> salvarMetaDia(double valor) => _set(_kMetaDia, valor.toString());

  /// Lembrete diário de encerramento: ligado? e horário "HH:mm".
  Future<bool> lembreteAtivo() async => (await _get(_kLembreteAtivo)) == '1';

  Future<void> salvarLembreteAtivo(bool ativo) =>
      _set(_kLembreteAtivo, ativo ? '1' : '0');

  Future<String> lembreteHora() async =>
      (await _get(_kLembreteHora)) ?? '21:00';

  Future<void> salvarLembreteHora(String hora) => _set(_kLembreteHora, hora);

  /// Primeira abertura guiada já foi concluída/pulada neste aparelho?
  Future<bool> onboardingConcluido() async => (await _get(_kOnboarding)) == '1';

  Future<void> salvarOnboardingConcluido() => _set(_kOnboarding, '1');

  /// v53: os custos/meta em uso são os valores de exemplo que o
  /// app traz de fábrica (quem pulou o onboarding herda esses
  /// números)? null = marca ainda não resolvida neste aparelho.
  Future<bool?> configExemplo() async {
    final v = await _get(_kConfigExemplo);
    return v == null ? null : v == '1';
  }

  Future<void> salvarConfigExemplo(bool exemplo) =>
      _set(_kConfigExemplo, exemplo ? '1' : '0');

  /// Últimos textos remotos bons (JSON), cache para abrir já com
  /// eles mesmo sem rede. Vazio = nunca baixou.
  Future<String?> textosCache() => _get(_kTextosCache);

  Future<void> salvarTextosCache(String json) => _set(_kTextosCache, json);

  /// Frases de voz que o app não entendeu (v18): registro só neste
  /// aparelho, nunca enviado pra nuvem. Serve pro motorista mostrar
  /// ao desenvolvedor e o vocabulário crescer nas próximas versões.
  /// Guarda no máximo as 50 mais recentes, sem repetir a mesma.
  Future<List<String>> frasesNaoEntendidas() async {
    final raw = await _get(_kFrasesNaoEntendidas);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List<dynamic>).cast<String>();
    } catch (_) {
      return [];
    }
  }

  Future<void> registrarFraseNaoEntendida(String frase) async {
    final limpa = frase.trim();
    if (limpa.isEmpty) return;
    final lista = await frasesNaoEntendidas();
    lista.remove(limpa);
    lista.insert(0, limpa);
    await _set(_kFrasesNaoEntendidas, jsonEncode(lista.take(50).toList()));
  }

  Future<void> limparFrasesNaoEntendidas() => _set(_kFrasesNaoEntendidas, '[]');

  /// v30: remoção do retroativo importado já rodou neste
  /// aparelho? '' = ainda não; 'pendente-sync' = removido local,
  /// nuvem por limpar; 'feito' = removido e sincronizado.
  /// Segunda abertura não repete nem mostra o aviso de novo.
  Future<String> retroativoRemovido() async =>
      (await _get(_kRetroativoRemovido)) ?? '';

  Future<void> salvarRetroativoRemovido(String estado) =>
      _set(_kRetroativoRemovido, estado);

  /// v41: atualização automática ligada? (padrão: sim). Quem
  /// grava de verdade é o canal nativo (cancela/agenda o job);
  /// aqui é a leitura da mesma chave para a tela.
  Future<bool> atualizacaoAutomatica() async =>
      (await _get(_kAtualizacaoAutomatica)) != '0';

  /// Último versionCode que abriu neste aparelho (0 = nunca).
  /// Serve para guiar religar a acessibilidade só na primeira
  /// abertura depois de atualizar.
  Future<int> ultimaVersaoVista() async =>
      int.tryParse((await _get(_kUltimaVersaoVista)) ?? '') ?? 0;

  Future<void> salvarUltimaVersaoVista(int codigo) =>
      _set(_kUltimaVersaoVista, '$codigo');

  /// v56 desempenho: uid cuja migração/restauração inicial já
  /// foi concluída neste aparelho. Sem isso, toda abertura
  /// reenviava o histórico inteiro ao Firestore em fila.
  Future<String?> uidMigrado() => _get(_kUidMigrado);

  Future<void> salvarUidMigrado(String uid) => _set(_kUidMigrado, uid);

  /// Identidade da conta proprietária do conjunto local de dados.
  /// Diferente de uidMigrado: este vínculo não é removido ao sair da conta.
  Future<String?> uidDonoDados() => _get(_kUidDonoDados);

  Future<void> salvarUidDonoDados(String uid) => _set(_kUidDonoDados, uid);

  /// v70: maior versionCode cujo "O que mudou" já foi visto
  /// neste aparelho. null = nunca (instalação nova ou versão
  /// anterior ao changelog — aí a base é a última versão
  /// vista, para o salto mostrar o acumulado etiquetado).
  Future<int?> changelogUltimoVisto() async {
    final v = await _get(_kChangelogVisto);
    return v == null ? null : int.tryParse(v);
  }

  Future<void> salvarChangelogVisto(int codigo) =>
      _set(_kChangelogVisto, '$codigo');

  /// v81: cache do nível de acesso, amarrado ao uid que o leu
  /// (trocar de conta não herda nível alheio). null = nunca lido.
  Future<int?> nivelCache(String uid) async {
    final v = await _get(_kNivelCache);
    if (v == null) return null;
    final partes = v.split('|');
    if (partes.length != 2 || partes[0] != uid) return null;
    return int.tryParse(partes[1]);
  }

  Future<void> salvarNivelCache(String uid, int nivel) =>
      _set(_kNivelCache, '$uid|$nivel');

  /// Bolinha flutuante opcional (padrão: desligada). Quem
  /// quer, liga na Conta; permissão de sobreposição só é
  /// pedida ao ligar.
  Future<bool> bolinhaFlutuante() async => (await _get(_kBolinha)) == '1';

  Future<void> salvarBolinhaFlutuante(bool ligada) =>
      _set(_kBolinha, ligada ? '1' : '0');

  /// Semáforo de corridas opcional (padrão: desligado, com
  /// aviso de risco de banimento ao ligar — módulo isolado,
  /// removível sem tocar no leitor).
  Future<bool> semaforoCorrida() async => (await _get(_kSemaforo)) == '1';

  Future<void> salvarSemaforoCorrida(bool ligado) =>
      _set(_kSemaforo, ligado ? '1' : '0');

  /// Limiares do semáforo do motorista: "verde|amarelo" em
  /// R$/km líquido. null = padrão do serviço.
  Future<String?> semaforoLimiares() => _get(_kSemaforoLimiares);

  Future<void> salvarSemaforoLimiares(double verde, double amarelo) =>
      _set(_kSemaforoLimiares, '$verde|$amarelo');

  /// Localização precisa do leitor (opt-in, padrão desligada):
  /// só com monitoramento ligado, captura pontual no embarque,
  /// nas paradas e no desembarque para guardar só
  /// bairro/cidade/UF. Coordenada nunca é gravada.
  Future<bool> localizacaoPrecisaLeitor() async =>
      (await _get(_kLocalizacaoPrecisaLeitor)) == '1';

  Future<void> salvarLocalizacaoPrecisaLeitor(bool ligada) =>
      _set(_kLocalizacaoPrecisaLeitor, ligada ? '1' : '0');

  /// Já existe configuração do motorista salva neste aparelho?
  /// (mesma chave do LocalRepository; só leitura de presença)
  Future<bool> temConfigSalva() async {
    final v = await _get('config_motorista_v1');
    return v != null && v.isNotEmpty;
  }

  /// A-03: caixa de saída durável do Firestore (JSON das
  /// operações pendentes). Diferente das preferências acima,
  /// falha aqui NÃO é engolida: leitura que falha lança (quem
  /// chama não pode tratar caixa ilegível como caixa vazia e
  /// sobrescrever operações pendentes) e escrita devolve se o
  /// commit síncrono do canal nativo confirmou no disco.
  Future<String?> outboxNuvem() =>
      _channel.invokeMethod<String>('get', {'key': _kOutboxNuvem});

  Future<bool> salvarOutboxNuvem(String json) async {
    try {
      await _channel.invokeMethod('set', {'key': _kOutboxNuvem, 'value': json});
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// Decide se a primeira abertura guiada deve aparecer (v14).
/// Quem já usa o app (tem lançamentos ou configuração salva) nunca
/// vê o onboarding: a flag é marcada como concluída em silêncio.
bool deveMostrarOnboarding({
  required bool flagConcluido,
  required bool temLancamentos,
  required bool temConfigSalva,
}) => !flagConcluido && !temLancamentos && !temConfigSalva;

/// v53: resolve a marca de "configuração de exemplo" na abertura.
/// Devolve o valor a gravar, ou null para não gravar nada agora.
/// Quem já configurou/usa o app (config salva ou lançamentos)
/// nunca é marcado; quem pulou o onboarding antes da v53 (flag
/// concluída, sem config nem lançamentos) herdou os exemplos e
/// passa a ver o aviso; instalação nova decide no onboarding.
bool? resolverConfigExemplo({
  required bool? flag,
  required bool onboardingConcluido,
  required bool temConfigSalva,
  required bool temLancamentos,
}) {
  if (flag != null) return null;
  if (temConfigSalva || temLancamentos) return false;
  if (onboardingConcluido) return true;
  return null;
}
