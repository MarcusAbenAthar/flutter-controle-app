import 'dart:convert';

import 'package:flutter/services.dart';

import 'preferencias.dart';
import 'rota.dart';

/// Favoritos e recentes do Orçamento (pedido do Marcus, 31/12):
/// o motorista salva nome + endereço (ex. "Henkel Jundiaí") e
/// depois encontra pelo nome na busca de início e de destino,
/// sem depender de a empresa existir no mapa gratuito. Recentes
/// são os últimos lugares usados no Orçamento.
///
/// Só entra aqui o que o motorista digitou ou selecionou no
/// Orçamento — nada vindo do leitor (sem nome de passageiro,
/// sem endereço de corrida). Favorito é local: selecionar não
/// faz chamada de rede; a rota usa as coordenadas salvas, quando
/// há, ou geocodifica o endereço salvo no cálculo, como já faz
/// com endereço digitado.
///
/// Persistência no padrão existente: mesmo canal de
/// armazenamento local das preferências/configuração, com a
/// chave amarrada ao uid dono dos dados locais
/// ([Preferencias.uidDonoDados]) — trocar de conta não herda
/// favorito/recente de outro motorista. Sem conta, chave local.
class LugarOrcamento {
  /// Nome que o motorista deu (ex. "Henkel Jundiaí"). Vazio em
  /// recente de endereço puro.
  final String nome;

  /// Endereço sem o nome e sem o número do campo separado
  /// (rua, bairro, cidade - UF).
  final String endereco;
  final String numero;
  final double? lat;
  final double? lon;

  const LugarOrcamento({
    this.nome = '',
    required this.endereco,
    this.numero = '',
    this.lat,
    this.lon,
  });

  String get titulo => nome.trim().isNotEmpty ? nome.trim() : endereco.trim();

  /// Endereço completo pra exibir/conferir, com o número.
  String get enderecoCompleto => enderecoComNumero(endereco, numero);

  /// Identidade do lugar: endereço + número normalizados.
  /// Mesmo endereço com outro nome é o mesmo lugar (recente
  /// não duplica; favorito atualiza).
  String get chave =>
      '${normalizarBuscaLugar(endereco)}|${numero.trim().toLowerCase()}';

  Map<String, dynamic> toJson() => {
        'nome': nome,
        'endereco': endereco,
        'numero': numero,
        if (lat != null) 'lat': lat,
        if (lon != null) 'lon': lon,
      };

  static LugarOrcamento? fromJson(dynamic json) {
    if (json is! Map) return null;
    final endereco = '${json['endereco'] ?? ''}'.trim();
    if (endereco.isEmpty) return null;
    return LugarOrcamento(
      nome: '${json['nome'] ?? ''}'.trim(),
      endereco: endereco,
      numero: '${json['numero'] ?? ''}'.trim(),
      lat: (json['lat'] as num?)?.toDouble(),
      lon: (json['lon'] as num?)?.toDouble(),
    );
  }

  /// Lugar a partir de uma sugestão selecionada no Orçamento.
  /// Empresa guarda nome + endereço dela; rua guarda o texto
  /// completo. O número é o do campo separado (o que o
  /// motorista digitou vence o da sugestão).
  factory LugarOrcamento.deSugestao(SugestaoEndereco s,
      {String numeroDigitado = ''}) {
    final numero =
        numeroDigitado.trim().isNotEmpty ? numeroDigitado.trim() : s.numero;
    if (s.ehEmpresa) {
      return LugarOrcamento(
        nome: s.titulo,
        endereco: s.endereco.isNotEmpty ? s.endereco : s.subtitulo,
        numero: numero,
        lat: s.lat,
        lon: s.lon,
      );
    }
    return LugarOrcamento(
      endereco: s.textoSelecionado(''),
      numero: numero,
      lat: s.lat,
      lon: s.lon,
    );
  }

  /// Sugestão equivalente, pra selecionar pelo mesmo caminho
  /// das sugestões do mapa (preenche campo, número e rota).
  SugestaoEndereco paraSugestao() => SugestaoEndereco(
        titulo: titulo,
        subtitulo: enderecoCompleto,
        numero: numero,
        lat: lat,
        lon: lon,
        ehEmpresa: nome.trim().isNotEmpty,
        endereco: endereco,
      );
}

/// Minúsculas sem acento, pra busca casar "henkel", "Henkel" e
/// "jundiai" com "Jundiaí". Pura para teste.
String normalizarBuscaLugar(String texto) {
  const acentos = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'ñ': 'n',
  };
  final buffer = StringBuffer();
  for (final letra in texto.toLowerCase().split('')) {
    buffer.write(acentos[letra] ?? letra);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool _casaConsulta(LugarOrcamento lugar, String consultaNormalizada) {
  if (consultaNormalizada.isEmpty) return true;
  final texto = normalizarBuscaLugar(
      '${lugar.nome} ${lugar.endereco} ${lugar.numero}');
  return consultaNormalizada
      .split(' ')
      .every((termo) => termo.isEmpty || texto.contains(termo));
}

/// Favoritos e recentes que casam com o texto digitado, pra
/// aparecerem na busca de início e de destino antes (e mesmo
/// sem) as sugestões do mapa. Favorito vem primeiro; lugar que
/// é favorito e recente aparece uma vez só, como favorito.
/// Consulta vazia devolve todos (lista de acesso). Pura.
List<({LugarOrcamento lugar, bool favorito})> buscarLugaresLocais({
  required List<LugarOrcamento> favoritos,
  required List<LugarOrcamento> recentes,
  required String consulta,
}) {
  final q = normalizarBuscaLugar(consulta);
  final vistos = <String>{};
  final resultado = <({LugarOrcamento lugar, bool favorito})>[];
  for (final lugar in favoritos) {
    if (_casaConsulta(lugar, q) && vistos.add(lugar.chave)) {
      resultado.add((lugar: lugar, favorito: true));
    }
  }
  for (final lugar in recentes) {
    if (_casaConsulta(lugar, q) && vistos.add(lugar.chave)) {
      resultado.add((lugar: lugar, favorito: false));
    }
  }
  return resultado;
}

/// Salva/atualiza favorito: mesmo endereço+número substitui o
/// anterior (nome/coordenada novos vencem) e vai pro topo.
/// Pura.
List<LugarOrcamento> adicionarFavorito(
    List<LugarOrcamento> favoritos, LugarOrcamento novo,
    {int maximo = 50}) {
  return [
    novo,
    for (final f in favoritos)
      if (f.chave != novo.chave) f,
  ].take(maximo).toList();
}

/// Registra uso: mais recente no topo, sem duplicar o mesmo
/// endereço+número, guardando só os últimos [maximo]. Pura.
List<LugarOrcamento> registrarRecente(
    List<LugarOrcamento> recentes, LugarOrcamento usado,
    {int maximo = 10}) {
  return [
    usado,
    for (final r in recentes)
      if (r.chave != usado.chave) r,
  ].take(maximo).toList();
}

List<LugarOrcamento> removerLugar(
        List<LugarOrcamento> lugares, LugarOrcamento alvo) =>
    [
      for (final l in lugares)
        if (l.chave != alvo.chave) l,
    ];

String codificarLugares(
        List<LugarOrcamento> favoritos, List<LugarOrcamento> recentes) =>
    jsonEncode({
      'favoritos': [for (final f in favoritos) f.toJson()],
      'recentes': [for (final r in recentes) r.toJson()],
    });

/// Leitura tolerante: JSON quebrado ou item inválido não
/// derruba a tela, só aquele item some. Pura.
({List<LugarOrcamento> favoritos, List<LugarOrcamento> recentes})
    decodificarLugares(String? json) {
  const vazio = (favoritos: <LugarOrcamento>[], recentes: <LugarOrcamento>[]);
  if (json == null || json.isEmpty) return vazio;
  try {
    final dados = jsonDecode(json);
    if (dados is! Map) return vazio;
    List<LugarOrcamento> lista(String chave) => [
          for (final item in (dados[chave] as List? ?? const []))
            if (LugarOrcamento.fromJson(item) case final lugar?) lugar,
        ];
    return (favoritos: lista('favoritos'), recentes: lista('recentes'));
  } catch (_) {
    return vazio;
  }
}

/// Chave de armazenamento por motorista: uid dono dos dados
/// locais, ou 'local' sem conta. Pura para teste de isolamento.
String chaveLugaresParaUid(String? uid) =>
    'orcamento_lugares_v1_${(uid == null || uid.isEmpty) ? 'local' : uid}';

/// Leitura/gravação no canal local existente. Backend e uid
/// injetáveis para teste; o padrão é o aparelho + conta atual.
class LugaresOrcamentoStore {
  static const _channel = MethodChannel('br.com.marcusaben.controle/storage');

  final Future<String?> Function(String chave)? _ler;
  final Future<void> Function(String chave, String valor)? _gravar;
  final Future<String?> Function()? _uidAtual;

  const LugaresOrcamentoStore({
    Future<String?> Function(String chave)? ler,
    Future<void> Function(String chave, String valor)? gravar,
    Future<String?> Function()? uidAtual,
  })  : _ler = ler,
        _gravar = gravar,
        _uidAtual = uidAtual;

  Future<String> _chave() async =>
      chaveLugaresParaUid(await (_uidAtual ?? Preferencias().uidDonoDados)());

  Future<({List<LugarOrcamento> favoritos, List<LugarOrcamento> recentes})>
      carregar() async {
    try {
      final chave = await _chave();
      final json = _ler != null
          ? await _ler(chave)
          : await _channel.invokeMethod<String>('get', {'key': chave});
      return decodificarLugares(json);
    } catch (_) {
      return (favoritos: <LugarOrcamento>[], recentes: <LugarOrcamento>[]);
    }
  }

  /// Falha ao gravar não derruba o orçamento em andamento.
  Future<void> salvar(List<LugarOrcamento> favoritos,
      List<LugarOrcamento> recentes) async {
    try {
      final chave = await _chave();
      final json = codificarLugares(favoritos, recentes);
      if (_gravar != null) {
        await _gravar(chave, json);
      } else {
        await _channel.invokeMethod('set', {'key': chave, 'value': json});
      }
    } catch (_) {}
  }
}
