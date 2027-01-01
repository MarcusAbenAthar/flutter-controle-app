import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'pedagios.dart';

/// Busca de endereço/empresa e rota do Orçamento, 100% gratuita e sem
/// chave (decisão do Marcus, 24/12: nada de Google Cloud/cartão).
///
/// Motor único de busca: Photon (komoot, dados OpenStreetMap), feito
/// para autocomplete e sem chave. A mesma barra resolve endereço com
/// número e empresa/local pelo nome: quando o resultado é um ponto de
/// interesse (empresa, shopping, hospital...), o nome vira o título e
/// o endereço completo vai no subtítulo, pra conferir antes de
/// calcular. Viés geográfico: localização do motorista, onde ele estiver.
///
/// Rota: OSRM público (km/tempo de carro, sem trânsito; a geometria
/// alimenta a detecção de pedágios em pedagios.dart). Pede
/// alternativas e devolve da mais rápida pra mais lenta, sem
/// duplicadas: o motorista escolhe na hora, padrão é a mais rápida
/// (decisão do Marcus, 24/12 — não necessariamente a mais curta).
/// Endereço digitado sem selecionar sugestão é geocodificado no
/// Nominatim, no máximo 1x ao calcular.
///
/// O número da casa tem campo separado na tela e entra na
/// consulta, na geocodificação e no texto do cliente via
/// [enderecoComNumero]. Sugestão sem aquele número guarda o
/// número digitado e a tela avisa ponto aproximado
/// ([pontoAproximado]): a coordenada é a da rua encontrada,
/// não a da porta, e o km pode variar.
///
/// v45: variações de consulta quando o nome não casa forte (ex.
/// "azaléias do campo" -> "portal azaléias do campo"), dedupe de
/// trechos da mesma rua, ordenação por proximidade do ponto de
/// referência (partida/destino já selecionado, senão localização do motorista)
/// com distância exibida, cache por prefixo pra resposta parcial
/// imediata e debounce curto na tela. Condomínio que o OSM não
/// mapeou (ex. Portal Azaléias do Campo, Hortolândia — conferido
/// 25/12 em Photon, Nominatim e Overpass: não existe na base) não
/// aparece por nome em nenhuma fonte gratuita sem chave; a tela
/// avisa e a rua/bairro próximo ou o endereço manual resolvem.
///
/// Limites respeitados: debounce na tela (280ms), cache em memória de
/// buscas/rotas recentes, espaçamento mínimo entre chamadas e
/// User-Agent identificado. Photon/OSRM públicos são "uso justo", sem
/// garantia de disponibilidade; Nominatim proíbe autocomplete (por
/// isso ele NÃO alimenta as sugestões, só o cálculo pontual, máx.
/// 1 req/s). Sem rede, a tela avisa e o km manual continua valendo.
class SugestaoEndereco {
  final String titulo;
  final String subtitulo;
  final String numero;
  final String distrito;
  final String cidadeUf;
  final String cep;
  final double? lat;
  final double? lon;

  /// Verdadeiro quando o resultado é empresa/local (POI do OSM), não
  /// um endereço de rua puro. O título é o nome do local e o
  /// subtítulo traz o endereço dele.
  final bool ehEmpresa;

  /// Endereço completo do local (rua, número, bairro, cidade - UF),
  /// sem o nome. Vazio em resultado de rua pura.
  final String endereco;

  /// Distância em linha reta até o ponto de referência real
  /// (partida/destino selecionado), quando há um. Null quando a
  /// ordenação usou só o viés regional.
  final double? distanciaKm;
  const SugestaoEndereco({
    required this.titulo,
    required this.subtitulo,
    this.numero = '',
    this.distrito = '',
    this.cidadeUf = '',
    this.cep = '',
    this.lat,
    this.lon,
    this.ehEmpresa = false,
    this.endereco = '',
    this.distanciaKm,
  });

  SugestaoEndereco comDistancia(double? km) => SugestaoEndereco(
        titulo: titulo,
        subtitulo: subtitulo,
        numero: numero,
        distrito: distrito,
        cidadeUf: cidadeUf,
        cep: cep,
        lat: lat,
        lon: lon,
        ehEmpresa: ehEmpresa,
        endereco: endereco,
        distanciaKm: km,
      );

  /// Texto que fica no campo ao selecionar: empresa mantém nome +
  /// endereço (o motorista confere os dois); rua mantém o número
  /// digitado quando a sugestão não traz número.
  String textoSelecionado(String textoDigitado) {
    if (ehEmpresa) {
      return [titulo, endereco].where((e) => e.isNotEmpty).join(' — ');
    }
    var tituloFinal = titulo;
    if (numero.isEmpty) {
      final num = extrairNumeroDigitado(textoDigitado);
      if (num != null && !tituloFinal.contains(num)) {
        tituloFinal = '$tituloFinal, $num';
      }
    }
    final partes = [tituloFinal, distrito, cidadeUf, cep]
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    return partes.join(', ');
  }
}

/// Número da casa digitado dentro do texto do endereço, quando
/// ele vem depois de vírgula ou no fim ("Rua X, 191",
/// "Rua X 191"). Número no meio do nome da rua ("Rua 15 de
/// Novembro") NÃO é número da casa e não casa aqui. Pura para
/// teste. O campo Número separado da tela é o caminho normal;
/// isto só aproveita quem digitou tudo num campo só.
String? extrairNumeroDigitado(String texto) {
  final m = RegExp(r'(?:,\s*|\s)(\d{1,6}[A-Za-z]?)\s*(?:,|$)')
      .firstMatch(texto.trim());
  return m?.group(1);
}

/// Endereço com o número do campo separado encaixado logo
/// depois da rua ("Rua X, 191, Bairro, Cidade - SP"). É o
/// texto que vai pra consulta do Photon, pra geocodificação
/// (Nominatim, quando não há sugestão selecionada) e pro texto
/// do cliente — o número digitado nunca some no caminho.
/// Se o texto já traz esse número como trecho, não duplica; se
/// a sugestão traz outro número, o digitado substitui o dela
/// no texto (o ponto continua o da sugestão — ver
/// [pontoAproximado]). Pura para teste.
String enderecoComNumero(String endereco, String numero,
    {SugestaoEndereco? sugestao}) {
  final texto = endereco.trim();
  final num = numero.trim();
  if (texto.isEmpty || num.isEmpty) return texto;
  final partes = texto.split(',').map((p) => p.trim()).toList();
  if (partes.contains(num)) return texto;
  final numeroSugestao = sugestao?.numero.trim() ?? '';
  if (numeroSugestao.isNotEmpty && partes.contains(numeroSugestao)) {
    partes[partes.indexOf(numeroSugestao)] = num;
    return partes.join(', ');
  }
  partes.insert(1, num);
  return partes.join(', ');
}

/// Verdadeiro quando o motorista digitou um número e a
/// sugestão selecionada não é esse número (a rua existe no
/// mapa, o número não — ou é outro). O ponto da rota é o da
/// rua encontrada, não o da porta: a tela guarda o número
/// digitado e avisa que o ponto é aproximado e o km pode
/// variar. Sem isto, o km saía do ponto da rua em silêncio
/// (caso 47,9 km contra 57 do Waze, com pedágio exato: a rota
/// era a mesma, o ponto de chegada é que não era o número).
bool pontoAproximado(SugestaoEndereco? sugestao, String numeroDigitado) {
  final num = numeroDigitado.trim();
  if (sugestao == null || num.isEmpty) return false;
  return sugestao.numero.trim() != num;
}

class RotaResultado {
  final double km;
  final int tempoMin;

  /// Linha da rota (OSRM), usada para detectar praças de pedágio
  /// atravessadas. Vazia quando a resposta não traz geometria.
  final List<PontoRota> geometria;
  const RotaResultado(this.km, this.tempoMin, {this.geometria = const []});
}

const _ufPorEstado = {
  'Acre': 'AC', 'Alagoas': 'AL', 'Amapá': 'AP', 'Amazonas': 'AM',
  'Bahia': 'BA', 'Ceará': 'CE', 'Distrito Federal': 'DF',
  'Espírito Santo': 'ES', 'Goiás': 'GO', 'Maranhão': 'MA',
  'Mato Grosso': 'MT', 'Mato Grosso do Sul': 'MS', 'Minas Gerais': 'MG',
  'Pará': 'PA', 'Paraíba': 'PB', 'Paraná': 'PR', 'Pernambuco': 'PE',
  'Piauí': 'PI', 'Rio de Janeiro': 'RJ', 'Rio Grande do Norte': 'RN',
  'Rio Grande do Sul': 'RS', 'Rondônia': 'RO', 'Roraima': 'RR',
  'Santa Catarina': 'SC', 'São Paulo': 'SP', 'Sergipe': 'SE',
  'Tocantins': 'TO',
};

/// Centro do viés geográfico (Campinas) e ponto de referência para
/// ordenar resultado local primeiro.
// v81 (Marcus 15:40): NENHUM viés fixo de cidade. A referência
// da busca é a localização do motorista (onde ele estiver,
// nível global) ou o outro endereço selecionado. Sem referência,
// a busca vai sem lat/lon — nunca Campinas/Hortolândia fixo.

/// Buscador de JSON injetável para teste; o padrão é HTTP de verdade.
typedef BuscadorJson = Future<dynamic> Function(Uri url);

Future<dynamic> _getJson(Uri url) async {
  const timeout = Duration(seconds: 12);
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final req = await client.getUrl(url).timeout(timeout);
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    req.headers.set(HttpHeaders.acceptLanguageHeader, 'pt-BR');
    req.headers.set(
        HttpHeaders.userAgentHeader, 'ControleDiario/1.39 (app motorista)');
    final resp = await req.close().timeout(timeout);
    final body = await resp.transform(utf8.decoder).join().timeout(timeout);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Serviço de busca respondeu ${resp.statusCode}.');
    }
    return jsonDecode(body);
  } on SocketException {
    throw Exception(
        'Sem conexão para buscar. Confira a internet ou preencha KM e tempo manualmente.');
  } finally {
    client.close(force: true);
  }
}

// Cache em memória (sessão) + espaçamento entre chamadas: respeita o
// uso justo dos serviços públicos e deixa a barra rápida ao repetir.
final _cacheSugestoes = <String, List<SugestaoEndereco>>{};
final _cacheRotas = <String, List<RotaResultado>>{};
final _cacheGeocode = <String, ({double lat, double lon})>{};
DateTime _ultimaChamadaPhoton = DateTime.fromMillisecondsSinceEpoch(0);
DateTime _ultimaChamadaNominatim = DateTime.fromMillisecondsSinceEpoch(0);
DateTime _ultimaChamadaOsrm = DateTime.fromMillisecondsSinceEpoch(0);

Future<void> _respeitarIntervalo(
    DateTime ultima, Duration minimo, void Function(DateTime) marcar) async {
  final espera = minimo - DateTime.now().difference(ultima);
  if (espera > Duration.zero) await Future<void>.delayed(espera);
  marcar(DateTime.now());
}

void _guardarCache<K, V>(Map<K, V> cache, K chave, V valor, int maximo) {
  cache.remove(chave);
  cache[chave] = valor;
  while (cache.length > maximo) {
    cache.remove(cache.keys.first);
  }
}

/// Chaves OSM que indicam empresa/local (não rua/cidade/bairro).
const _chavesEmpresa = {
  'amenity', 'shop', 'office', 'tourism', 'leisure', 'healthcare',
  'industrial', 'craft', 'aeroway', 'railway', 'building',
  // Condomínio/loteamento no OSM costuma ser landuse=residential
  // ou place=neighbourhood com nome próprio.
  'landuse', 'place',
};

String _normalizar(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[áàâãä]'), 'a')
    .replaceAll(RegExp(r'[éèêë]'), 'e')
    .replaceAll(RegExp(r'[íìîï]'), 'i')
    .replaceAll(RegExp(r'[óòôõö]'), 'o')
    .replaceAll(RegExp(r'[úùûü]'), 'u')
    .replaceAll('ç', 'c')
    .trim();

double _distanciaKm(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371.0;
  final dLat = (lat2 - lat1) * math.pi / 180;
  final dLon = (lon2 - lon1) * math.pi / 180;
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180) *
          math.cos(lat2 * math.pi / 180) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return 2 * r * math.asin(math.sqrt(a));
}

/// Palavras que não distinguem o local buscado (tipo do lugar e
/// conectores): saem da comparação forte e das variações.
const _palavrasGenericas = {
  'condominio', 'residencial', 'portal', 'edificio', 'predio',
  'do', 'da', 'de', 'dos', 'das', 'e',
};

List<String> _tokensSignificativos(String texto) => _normalizar(texto)
    .split(RegExp(r'[^a-z0-9]+'))
    .where((t) =>
        t.length >= 3 &&
        !_palavrasGenericas.contains(t) &&
        !RegExp(r'[0-9]').hasMatch(t))
    .toList();

/// Variações da consulta pra quando o nome não casa forte na
/// primeira tentativa: sem "condomínio/residencial", com "portal"
/// na frente (nome oficial de muito condomínio da região) e sem
/// acento. Pura para teste.
List<String> variacoesConsultaBusca(String consulta) {
  final original = consulta.trim();
  final semGenericas = original
      .split(RegExp(r'\s+'))
      .where((t) => !_palavrasGenericas.contains(_normalizar(t)))
      .join(' ');
  final variacoes = <String>[];
  void adicionar(String v) {
    final limpa = v.trim();
    if (limpa.isEmpty) return;
    if (_normalizar(limpa) == _normalizar(original)) return;
    if (variacoes.any((e) => _normalizar(e) == _normalizar(limpa))) return;
    variacoes.add(limpa);
  }

  adicionar(semGenericas);
  if (!_normalizar(original).startsWith('portal ')) {
    adicionar('portal $semGenericas');
  }
  adicionar(_normalizar(original));
  return variacoes.take(2).toList();
}

/// Pontuação textual da sugestão contra a consulta: título que
/// contém todos os tokens significativos vale mais; cidade
/// digitada que casa com a cidade do resultado desempata forte;
/// local (empresa/condomínio) ganha bônus pequeno.
int _pontuacaoBusca(SugestaoEndereco s, String consulta) {
  final tituloNorm = _normalizar(s.titulo);
  final tokens = _tokensSignificativos(consulta);
  var pontos = 0;
  if (tokens.isNotEmpty && tokens.every(tituloNorm.contains)) {
    pontos += 60;
    if (tituloNorm.startsWith(tokens.first)) pontos += 10;
  } else {
    pontos += tokens.where(tituloNorm.contains).length * 8;
  }
  final cidade = _normalizar(s.cidadeUf.split(' - ').first);
  if (cidade.isNotEmpty && _normalizar(consulta).contains(cidade)) {
    pontos += 40;
  }
  if (s.ehEmpresa) pontos += 10;
  // Número exato manda: sugestão que É o número digitado passa
  // na frente do ponto genérico da mesma rua, mesmo que o
  // ponto da rua esteja mais perto da referência. Sem isto a
  // ordenação ignorava o número (tokens só têm letras) e o km
  // saía do trecho errado da rua.
  if (s.numero.isNotEmpty) {
    final numerosConsulta = RegExp(r'\d{1,6}[A-Za-z]?')
        .allMatches(consulta)
        .map((m) => m.group(0))
        .toSet();
    if (numerosConsulta.contains(s.numero.trim())) pontos += 50;
  }
  return pontos;
}

/// Verdadeiro quando alguma sugestão realmente casa com o nome
/// buscado (todos os tokens significativos no título). Sem isso,
/// o local provavelmente não está no mapa gratuito e a tela
/// avisa em vez de fingir que a rua parecida é o lugar.
bool buscaTemCorrespondenciaForte(
    List<SugestaoEndereco> sugestoes, String consulta) {
  // Cidade digitada não precisa estar no título do local.
  final cidades = sugestoes
      .map((s) => _normalizar(s.cidadeUf.split(' - ').first))
      .toSet();
  final tokens = _tokensSignificativos(consulta)
      .where((t) => !cidades.contains(t))
      .toList();
  if (tokens.isEmpty) return sugestoes.isNotEmpty;
  return sugestoes.any(
      (s) => tokens.every(_normalizar(s.titulo).contains));
}

/// Remove duplicados: mesmo título normalizado + cidade, com
/// coordenadas próximas (trechos da mesma rua que o Photon
/// devolve repetidos) ou subtítulo idêntico. Mantém o primeiro
/// da lista já ordenada (mais relevante/perto).
List<SugestaoEndereco> deduplicarSugestoes(
    List<SugestaoEndereco> sugestoes) {
  final unicas = <SugestaoEndereco>[];
  for (final s in sugestoes) {
    final duplicada = unicas.any((u) {
      if (_normalizar(u.titulo) != _normalizar(s.titulo)) return false;
      if (_normalizar(u.cidadeUf) != _normalizar(s.cidadeUf)) return false;
      if (_normalizar(u.subtitulo) == _normalizar(s.subtitulo)) {
        return true;
      }
      if (u.lat == null || s.lat == null) return false;
      return _distanciaKm(u.lat!, u.lon!, s.lat!, s.lon!) <= 0.6;
    });
    if (!duplicada) unicas.add(s);
  }
  return unicas;
}

/// Ordena por pontuação textual e, dentro dela, por distância do
/// ponto de referência (partida/destino selecionado ou viés
/// regional). Pura para teste.
List<SugestaoEndereco> ordenarSugestoes(
  List<SugestaoEndereco> sugestoes,
  String consulta, {
  double? referenciaLat,
  double? referenciaLon,
  bool referenciaReal = false,
}) {
  final comDistancia = [
    for (final s in sugestoes)
      s.comDistancia(
        referenciaReal && s.lat != null && referenciaLat != null && referenciaLon != null
            ? _distanciaKm(referenciaLat, referenciaLon, s.lat!, s.lon!)
            : null,
      ),
  ];
  double distancia(SugestaoEndereco s) =>
      (s.lat == null || referenciaLat == null || referenciaLon == null)
          ? double.infinity
          : _distanciaKm(referenciaLat, referenciaLon, s.lat!, s.lon!);
  final ordem = List.generate(comDistancia.length, (i) => i);
  bool cidadeDigitada(SugestaoEndereco s) {
    final cidade = _normalizar(s.cidadeUf.split(' - ').first);
    return cidade.isNotEmpty && _normalizar(consulta).contains(cidade);
  }

  ordem.sort((a, b) {
    final da = distancia(comDistancia[a]);
    final db = distancia(comDistancia[b]);
    // v81: faixa de distância ANTES da pontuação — POI famoso
    // longe não passa na frente de rua local (bug Manaus).
    // Isenção: cidade digitada na consulta ("rua x Manaus")
    // continua achando a cidade pedida, longe ou não.
    int faixa(SugestaoEndereco s, double d) =>
        (d <= 80 || cidadeDigitada(s)) ? 0 : 1;
    final faixaA = faixa(comDistancia[a], da);
    final faixaB = faixa(comDistancia[b], db);
    if (faixaA != faixaB) return faixaA.compareTo(faixaB);
    final pa = _pontuacaoBusca(comDistancia[a], consulta);
    final pb = _pontuacaoBusca(comDistancia[b], consulta);
    if (pa != pb) return pb.compareTo(pa);
    if (da != db) return da.compareTo(db);
    return a.compareTo(b);
  });
  return deduplicarSugestoes([for (final i in ordem) comDistancia[i]])
      .take(6)
      .toList();
}

/// Converte a resposta do Photon em sugestões. Pura para teste.
///
/// Empresa/local: título = nome, subtítulo = endereço completo.
/// Rua: título = rua (+número), subtítulo = bairro/cidade/CEP.
/// Ordena: nome que casa com a busca primeiro, depois o mais perto
/// do ponto de referência (resultado local antes do homônimo longe),
/// sem duplicados de trecho da mesma rua.
List<SugestaoEndereco> parseSugestoesPhoton(dynamic dados, String consulta,
    {double? referenciaLat,
    double? referenciaLon,
    bool referenciaReal = false}) {
  final features = (dados is Map ? dados['features'] : null) as List? ?? [];
  final vistos = <String>{};
  final resultado = <SugestaoEndereco>[];
  for (final f in features) {
    if (f is! Map) continue;
    final props = (f['properties'] as Map?) ?? {};
    if (props['countrycode'] != 'BR') continue;
    final coords = ((f['geometry'] as Map?)?['coordinates'] as List?) ?? [];
    if (coords.length < 2) continue;
    final lon = (coords[0] as num).toDouble();
    final lat = (coords[1] as num).toDouble();
    final nome = (props['name'] ?? '') as String;
    final rua = (props['street'] ?? '') as String;
    final numero = (props['housenumber'] ?? '') as String;
    final uf = _ufPorEstado[props['state']] ?? (props['state'] ?? '') as String;
    final cidadeUf = [props['city'] ?? props['county'] ?? '', uf]
        .where((e) => (e as String).isNotEmpty)
        .join(' - ');
    final distrito = (props['district'] ?? '') as String;
    final cep = (props['postcode'] ?? '') as String;
    final osmKey = (props['osm_key'] ?? '') as String;
    final ehEmpresa = nome.isNotEmpty &&
        nome != rua &&
        (_chavesEmpresa.contains(osmKey) || rua.isNotEmpty);
    final ruaNumero = [rua, numero].where((e) => e.isNotEmpty).join(', ');
    final String titulo;
    final String subtitulo;
    final String endereco;
    if (ehEmpresa) {
      titulo = nome;
      endereco = [ruaNumero, distrito, cidadeUf]
          .where((e) => e.isNotEmpty)
          .join(', ');
      subtitulo = [endereco, cep].where((e) => e.isNotEmpty).join(' • ');
    } else {
      titulo = ruaNumero.isNotEmpty ? ruaNumero : nome;
      endereco = '';
      subtitulo =
          [distrito, cidadeUf, cep].where((e) => e.isNotEmpty).join(' • ');
    }
    if (titulo.isEmpty) continue;
    final chave =
        '$titulo|$subtitulo|${lat.toStringAsFixed(5)},${lon.toStringAsFixed(5)}';
    if (!vistos.add(chave)) continue;
    resultado.add(SugestaoEndereco(
      titulo: titulo,
      subtitulo: subtitulo,
      numero: numero,
      distrito: distrito,
      cidadeUf: cidadeUf,
      cep: cep,
      lat: lat,
      lon: lon,
      ehEmpresa: ehEmpresa,
      endereco: endereco,
    ));
  }
  return ordenarSugestoes(resultado, consulta,
      referenciaLat: referenciaLat,
      referenciaLon: referenciaLon,
      referenciaReal: referenciaReal);
}

String _chaveCacheSugestoes(
        String consulta, double? referenciaLat, double? referenciaLon) =>
    '${_normalizar(consulta)}|${referenciaLat?.toStringAsFixed(2) ?? 'sem'},'
    '${referenciaLon?.toStringAsFixed(2) ?? 'ref'}';

/// Resultado parcial imediato do cache: se uma busca anterior é
/// prefixo da atual, filtra o que já se sabe enquanto a rede
/// responde. Null quando não há nada aproveitável.
List<SugestaoEndereco>? sugestoesEmCache(String texto,
    {double? referenciaLat, double? referenciaLon}) {
  final consulta = _normalizar(texto.trim());
  if (consulta.length < 4) return null;
  final exata =
      _cacheSugestoes[_chaveCacheSugestoes(texto, referenciaLat, referenciaLon)];
  if (exata != null) return exata;
  final sufixoRef =
      _chaveCacheSugestoes('', referenciaLat, referenciaLon).split('|').last;
  for (final entrada in _cacheSugestoes.entries) {
    final partes = entrada.key.split('|');
    final chaveConsulta = partes.first;
    if (partes.length > 1 && partes.last != sufixoRef) continue;
    if (chaveConsulta.length >= 4 && consulta.startsWith(chaveConsulta)) {
      if (entrada.value.isNotEmpty) return entrada.value;
    }
  }
  return null;
}

Future<List<SugestaoEndereco>> _buscarPhoton(
  String consulta, {
  required double? referenciaLat,
  required double? referenciaLon,
  required bool referenciaReal,
  BuscadorJson? buscador,
}) async {
  await _respeitarIntervalo(_ultimaChamadaPhoton,
      const Duration(milliseconds: 250), (t) => _ultimaChamadaPhoton = t);
  final url = Uri.https('photon.komoot.io', '/api', {
    'q': consulta,
    'limit': '12',
    if (referenciaLat != null && referenciaLon != null) ...{
      'lat': '$referenciaLat',
      'lon': '$referenciaLon',
    },
  });
  final dados = await (buscador ?? _getJson)(url);
  return parseSugestoesPhoton(dados, consulta,
      referenciaLat: referenciaLat,
      referenciaLon: referenciaLon,
      referenciaReal: referenciaReal);
}

/// Sugestões da barra: endereço e empresa/condomínio na mesma
/// busca (Photon). Sem correspondência forte do nome, tenta as
/// variações em paralelo e mescla — é o que acha condomínio
/// cadastrado como "Portal ..." quando o motorista digita só o
/// nome. Referência = partida/destino já selecionado (distância
/// exibida) ou localização do motorista.
Future<List<SugestaoEndereco>> buscarSugestoes(String texto,
    {BuscadorJson? buscador,
    double? referenciaLat,
    double? referenciaLon,
    bool referenciaReal = false}) async {
  final consulta = texto.trim();
  final chave = _chaveCacheSugestoes(consulta, referenciaLat, referenciaLon);
  final emCache = _cacheSugestoes[chave];
  if (emCache != null) return emCache;
  var sugestoes = await _buscarPhoton(consulta,
      referenciaLat: referenciaLat,
      referenciaLon: referenciaLon,
      referenciaReal: referenciaReal,
      buscador: buscador);
  if (!buscaTemCorrespondenciaForte(sugestoes, consulta)) {
    final variacoes = variacoesConsultaBusca(consulta);
    if (variacoes.isNotEmpty) {
      final extras = await Future.wait([
        for (final v in variacoes)
          _buscarPhoton(v,
                  referenciaLat: referenciaLat,
                  referenciaLon: referenciaLon,
                  referenciaReal: referenciaReal,
                  buscador: buscador)
              .catchError((_) => <SugestaoEndereco>[]),
      ]);
      sugestoes = ordenarSugestoes(
        [...sugestoes, for (final lista in extras) ...lista],
        consulta,
        referenciaLat: referenciaLat,
        referenciaLon: referenciaLon,
        referenciaReal: referenciaReal,
      );
    }
  }
  _guardarCache(_cacheSugestoes, chave, sugestoes, 40);
  return sugestoes;
}

/// Geocodifica endereço digitado sem seleção (Nominatim, 1 req/s,
/// só no cálculo — nunca no autocomplete, como manda a política).
Future<({double lat, double lon})> _geocodificar(
    String endereco, String rotulo, BuscadorJson? buscador,
    {({double lat, double lon})? referencia}) async {
  final chave = _normalizar(endereco);
  final emCache = _cacheGeocode[chave];
  if (emCache != null) return emCache;
  await _respeitarIntervalo(_ultimaChamadaNominatim,
      const Duration(milliseconds: 1100),
      (t) => _ultimaChamadaNominatim = t);
  final url = Uri.https('nominatim.openstreetmap.org', '/search', {
    'format': 'jsonv2',
    'limit': '1',
    'countrycodes': 'br',
    // v81: viewbox derivado da referência do motorista; sem
    // referência, sem viewbox (nunca cidade fixa).
    if (referencia != null)
      'viewbox': '${referencia.lon - 0.85},${referencia.lat + 0.75},'
          '${referencia.lon + 0.85},${referencia.lat - 0.75}',
    'q': endereco,
  });
  final dados = await (buscador ?? _getJson)(url);
  final primeiro = dados is List && dados.isNotEmpty ? dados.first : null;
  final lat = double.tryParse('${primeiro?['lat'] ?? ''}');
  final lon = double.tryParse('${primeiro?['lon'] ?? ''}');
  if (primeiro == null || lat == null || lon == null) {
    throw Exception(
        'Não encontrei o endereço de $rotulo. Selecione uma sugestão da lista ou deixe o endereço mais completo, com bairro, cidade e estado — ou preencha KM e tempo manualmente.');
  }
  final ponto = (lat: lat, lon: lon);
  _guardarCache(_cacheGeocode, chave, ponto, 40);
  return ponto;
}

/// Converte a resposta do OSRM em alternativas ordenadas da mais
/// rápida (menor duração) pra mais lenta, sem duplicadas (km e
/// tempo praticamente iguais = mesma rota). Pura para teste.
List<RotaResultado> parseRotasOsrm(dynamic dados) {
  if (dados is! Map || dados['code'] != 'Ok') return const [];
  final rotas = <RotaResultado>[];
  for (final rota in (dados['routes'] as List?) ?? []) {
    if (rota is! Map) continue;
    final distancia = (rota['distance'] as num?)?.toDouble();
    final duracao = (rota['duration'] as num?)?.toDouble();
    if (distancia == null || duracao == null) continue;
    final coordenadas =
        ((rota['geometry'] as Map?)?['coordinates'] as List?) ?? [];
    final geometria = <PontoRota>[
      for (final c in coordenadas)
        if (c is List && c.length >= 2 && c[0] is num && c[1] is num)
          PontoRota((c[1] as num).toDouble(), (c[0] as num).toDouble()),
    ];
    rotas.add(RotaResultado(
      (distancia / 100).round() / 10,
      (duracao / 60).ceil(),
      geometria: geometria,
    ));
  }
  rotas.sort((a, b) => a.tempoMin.compareTo(b.tempoMin));
  final unicas = <RotaResultado>[];
  for (final rota in rotas) {
    final duplicada = unicas.any((u) =>
        (u.km - rota.km).abs() <= math.max(0.5, rota.km * 0.01) &&
        (u.tempoMin - rota.tempoMin).abs() <= 2);
    if (!duplicada) unicas.add(rota);
  }
  return unicas;
}

/// A rota mais rápida da resposta do OSRM. Pura para teste;
/// `null` se inválida.
RotaResultado? parseRotaOsrm(dynamic dados) =>
    parseRotasOsrm(dados).firstOrNull;

/// Rotas de carro pelo OSRM público, da mais rápida pra mais lenta
/// (km e tempo sem trânsito; pedágio é em pedagios.dart, por rota,
/// e o valor continua editável manualmente). Quando o OSRM não
/// devolve alternativa útil, a lista tem só a mais rápida.
Future<List<RotaResultado>> buscarRotas({
  required String inicio,
  required String destino,
  SugestaoEndereco? inicioSel,
  SugestaoEndereco? destinoSel,
  BuscadorJson? buscador,
  ({double lat, double lon})? referencia,
}) async {
  final origem = (inicioSel?.lat != null && inicioSel?.lon != null)
      ? (lat: inicioSel!.lat!, lon: inicioSel.lon!)
      : await _geocodificar(inicio, 'início', buscador,
          referencia: referencia);
  final chegada = (destinoSel?.lat != null && destinoSel?.lon != null)
      ? (lat: destinoSel!.lat!, lon: destinoSel.lon!)
      : await _geocodificar(destino, 'destino', buscador,
          referencia: referencia);
  final chave =
      '${origem.lat.toStringAsFixed(5)},${origem.lon.toStringAsFixed(5)};'
      '${chegada.lat.toStringAsFixed(5)},${chegada.lon.toStringAsFixed(5)}';
  final emCache = _cacheRotas[chave];
  if (emCache != null) return emCache;
  await _respeitarIntervalo(_ultimaChamadaOsrm,
      const Duration(milliseconds: 1100), (t) => _ultimaChamadaOsrm = t);
  final url = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/${origem.lon},${origem.lat};${chegada.lon},${chegada.lat}?overview=full&geometries=geojson&steps=false&alternatives=3');
  final dados = await (buscador ?? _getJson)(url);
  final rotas = parseRotasOsrm(dados);
  if (rotas.isEmpty) {
    throw Exception(
        'Não encontrei uma rota de carro entre esses endereços. Confira os endereços ou preencha KM e tempo manualmente.');
  }
  _guardarCache(_cacheRotas, chave, rotas, 40);
  return rotas;
}
