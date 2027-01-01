import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

/// Detecção de pedágios da rota do Orçamento, 100% gratuita e sem
/// chave (decisão do Marcus, 24/12: nada de Google Cloud/cartão).
///
/// Como funciona, em duas camadas:
/// 1. Base curada local ([pracasConhecidas]) das praças da região de
///    Campinas e corredores vizinhos, com preço de carro de passeio
///    conferido em fonte pública na data da tabela
///    ([dataTabelaPedagios]). A geometria da rota mais rápida (OSRM)
///    é cruzada com a posição de cada praça: só entra praça que a
///    rota realmente atravessa — proximidade apertada à geometria e,
///    nas direcionais, rumo de viagem compatível (par Caieiras/Campo
///    Limpo cobra uma vez, no sentido real).
/// 2. OpenStreetMap via Overpass (barrier=toll_booth /
///    highway=toll_gantry) ao longo da rota, pra não deixar praça
///    fora da base passar em silêncio: praça detectada sem preço
///    conhecido vira alerta claro na tela, nunca total "fechado"
///    fingindo que não há pedágio. Quando o OSM traz a tarifa
///    (tag charge), ela é usada e rotulada como vinda do OSM.
///    Cabine de rodovia paralela/alternativa (ex.: Rodoanel no
///    entroncamento com a Bandeirantes) não entra nem como alerta:
///    exige ponto sobre a geometria e sentido compatível com o da
///    viagem. Pórticos free flow atravessados viram um alerta único
///    consolidado (cobrança por trecho, não por pórtico), nunca uma
///    lista de pórticos "sem preço".
///
/// Preço de pedágio muda (reajuste anual): a tela mostra origem e
/// data da tabela e o valor continua editável manualmente sempre.
/// Valor digitado pelo motorista nunca é sobrescrito sem aviso.
///
/// Limites respeitados: uma consulta Overpass por cálculo de rota
/// (ação do usuário, nunca autocomplete), cache em memória por
/// rota, espaçamento mínimo entre consultas e User-Agent
/// identificado. Se a consulta falhar, a base local ainda vale e a
/// tela avisa que a conferência ficou incompleta.
class PontoRota {
  final double lat;
  final double lon;
  const PontoRota(this.lat, this.lon);
}

/// Praça da base curada local.
class PracaConhecida {
  final String nome;
  final String rodovia;
  final double lat;
  final double lon;

  /// Tarifa de carro de passeio (categoria 1), só a ida.
  final double preco;

  /// Rumo de viagem cobrado, em graus (0 = norte, 90 = leste),
  /// quando a praça cobra num sentido só. `null` = cobra nos dois
  /// sentidos (praças direcionais contam uma vez).
  final double? rumoCobradoGraus;

  /// Distância máxima própria (km) entre o ponto da praça e a linha
  /// da rota. Praça em alça de retorno/ramo (Paulínia B) fica ao
  /// lado da pista principal: o trajeto direto passa abeam dela a
  /// dezenas de metros sem atravessar, então o raio dela é bem mais
  /// apertado que o geral — só entra quem realmente entra na alça.
  final double? distanciaMaximaKm;

  /// Grupo de praças mutuamente exclusivas: são trajetos
  /// diferentes do mesmo corredor (Paulínia A = direto sentido
  /// Cosmópolis, Paulínia B = retorno a Paulínia), nunca somam na
  /// mesma rota. Se as duas casarem com a geometria, fica a de
  /// maior [prioridadeGrupo] (o trajeto direto).
  final String? grupoExclusivo;
  final int prioridadeGrupo;

  const PracaConhecida(
    this.nome,
    this.rodovia,
    this.lat,
    this.lon,
    this.preco, {
    this.rumoCobradoGraus,
    this.distanciaMaximaKm,
    this.grupoExclusivo,
    this.prioridadeGrupo = 0,
  });
}

/// Praça detectada na rota, com preço quando conhecido.
class PracaDetectada {
  final String nome;
  final String rodovia;

  /// `null` = praça existe na rota, mas o preço não é conhecido:
  /// a tela alerta e o total não passa como fechado.
  final double? preco;

  /// 'tabela' (base local), 'osm' (tarifa da tag charge do OSM) ou
  /// 'desconhecida' (só a existência é conhecida).
  final String fonte;

  /// Posição da praça, pro marcador no mapa da rota. `null` quando
  /// a posição não é conhecida.
  final double? lat;
  final double? lon;

  const PracaDetectada({
    required this.nome,
    this.rodovia = '',
    this.preco,
    required this.fonte,
    this.lat,
    this.lon,
  });
}

class ResultadoPedagios {
  final List<PracaDetectada> pracas;

  /// Falso quando a consulta ao OSM falhou (sem rede/timeout): a
  /// base local foi conferida, mas praça fora dela pode ter passado.
  final bool verificacaoCompleta;

  const ResultadoPedagios(this.pracas, {this.verificacaoCompleta = true});

  bool get temPedagio => pracas.isNotEmpty;
  bool get temSemPreco => pracas.any((p) => p.preco == null);
  double get totalConhecido =>
      pracas.fold(0.0, (soma, p) => soma + (p.preco ?? 0));
}

/// Data da tabela de preços da base local, mostrada na tela.
const dataTabelaPedagios = 'jul/2026';

/// Fonte dos preços da base local, mostrada na tela.
const fonteTabelaPedagios = 'ARTESP/concessionárias';

/// Base curada: região de Campinas primeiro, corredores vizinhos
/// depois. Coordenadas do OpenStreetMap; preços conferidos em
/// fonte pública (ver [dataTabelaPedagios]). Praça fora da base não
/// some: o OSM detecta e a tela alerta sem preço.
const pracasConhecidas = <PracaConhecida>[
  // SP-332 Rodovia Professor Zeferino Vaz (Rota das Bandeiras).
  // Paulínia A (km 135,5) é a praça do trajeto direto e cobra nos
  // DOIS sentidos (Alesp e iCarros na abertura, 2009: km 135,5
  // "cobrança em cada sentido da via", bidirecional; Marcus
  // confirmou 25/12 que paga na volta Hortolândia↔Cosmópolis —
  // a base anterior tinha os sentidos trocados). Paulínia B
  // (km 132,5) fica na alça de retorno a Paulínia/Replan e cobra
  // num sentido só (o de quem entra na alça vindo do sentido
  // Cosmópolis): quem segue direto passa ao lado dela sem
  // atravessar — são dois trajetos, nunca somam na mesma rota.
  // Por isso B tem raio apertado e as duas formam grupo
  // exclusivo, com A vencendo.
  PracaConhecida('Paulínia B', 'SP-332', -22.71305, -47.14268, 17.50,
      rumoCobradoGraus: 0,
      distanciaMaximaKm: 0.035,
      grupoExclusivo: 'paulinia-sp332'),
  PracaConhecida('Paulínia A', 'SP-332', -22.69015, -47.15501, 12.60,
      grupoExclusivo: 'paulinia-sp332', prioridadeGrupo: 1),
  PracaConhecida('Engenheiro Coelho', 'SP-332', -22.51456, -47.19283, 9.60),
  // Corredor Dom Pedro (Rota das Bandeiras): SP-065, SP-063, SP-360
  PracaConhecida('Louveira', 'SP-063', -23.05526, -46.89422, 4.10),
  PracaConhecida('Itatiba', 'SP-065', -22.95420, -46.85940, 16.10),
  PracaConhecida('Atibaia', 'SP-065', -23.09436, -46.62614, 11.10),
  PracaConhecida('Jundiaí', 'SP-360', -23.07695, -46.84135, 6.40),
  // SP-330 Rodovia Anhanguera (Motiva AutoBAn)
  PracaConhecida('Valinhos', 'SP-330', -23.01660, -47.02090, 14.30),
  PracaConhecida('Nova Odessa', 'SP-330', -22.77085, -47.23890, 12.80),
  PracaConhecida('Limeira', 'SP-330', -22.52530, -47.41850, 9.70),
  // SP-348 Rodovia dos Bandeirantes (Motiva AutoBAn). Caieiras e
  // Campo Limpo são par direcional: uma cobrança por passagem.
  PracaConhecida('Campo Limpo', 'SP-348', -23.32289, -46.82324, 14.50,
      rumoCobradoGraus: 0),
  PracaConhecida('Caieiras', 'SP-348', -23.34722, -46.81326, 14.50,
      rumoCobradoGraus: 180),
  PracaConhecida('Itupeva', 'SP-348', -23.05784, -47.04452, 14.30),
  PracaConhecida('Sumaré', 'SP-348', -22.85755, -47.30054, 12.80),
  // SP-324 Eng. Miguel Melhado Campos (DER-SP, Vinhedo–Viracopos)
  PracaConhecida('Vinhedo', 'SP-324', -23.05667, -47.04127, 8.40),
  // SP-075 Rodovia Santos Dumont (Via Colinas). Ponto médio entre a
  // praça principal e o bloqueio associado: uma cobrança só.
  PracaConhecida('Indaiatuba', 'SP-075', -23.05910, -47.15080, 20.30),
  // SP-101 (Rodovias do Tietê) e SP-308 Rodovia do Açúcar
  PracaConhecida('Monte Mor', 'SP-101', -22.97811, -47.35140, 10.60),
  PracaConhecida('Rafard', 'SP-101', -23.05078, -47.57541, 7.50),
  PracaConhecida('Salto', 'SP-308', -23.13467, -47.36071, 5.20),
  PracaConhecida('Rio das Pedras', 'SP-308', -22.84537, -47.56013, 11.50),
  // SP-340 Rodovia Adhemar Pereira de Barros (Rota Mogiana)
  PracaConhecida('Jaguariúna', 'SP-340', -22.77113, -47.02201, 8.80),
  // SP-147 (Intervias)
  PracaConhecida('Mogi Mirim', 'SP-147', -22.45670, -46.90221, 11.70),
  PracaConhecida('Limeira (SP-147)', 'SP-147', -22.48911, -47.24987, 13.30),
  PracaConhecida('Iracemápolis', 'SP-147', -22.65443, -47.51887, 9.10),
  // Corredores vizinhos: SP-300, SP-280, SP-127, BR-381
  PracaConhecida('Itupeva (SP-300)', 'SP-300', -23.23540, -47.04260, 11.10),
  PracaConhecida('Porto Feliz', 'SP-280', -23.22751, -47.56261, 11.50),
  PracaConhecida('Boituva', 'SP-280', -23.31540, -47.63950, 14.50),
  PracaConhecida('Rio Claro', 'SP-127', -22.54428, -47.58244, 9.20),
  PracaConhecida('Mairiporã', 'BR-381', -23.32231, -46.58115, 3.70),
];

/// Distância máxima (km) entre a praça da base local e a linha da
/// rota. O ponto da base pode ficar entre as duas pistas da praça
/// (ex.: Itupeva a 39 m da pista sentido capital), então 100 m
/// cobre a praça atravessada; praça do sentido oposto (Campo Limpo
/// a 53 m) sai pelo rumo cobrado, não pela distância.
const _distanciaMaximaBaseKm = 0.10;

/// Distância máxima (km) de cabine/pórtico do OSM à linha da rota.
/// Nó de cabine fica sobre a pista da via; 45 m pega a cabine da
/// pista percorrida sem pegar a praça da pista oposta nem a cabine
/// de rodovia paralela no entroncamento (P3 do Rodoanel fica a 65 m
/// da Bandeirantes; P2, a 31 m, sai pelo sentido oposto).
const _distanciaMaximaOsmKm = 0.045;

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

/// Distância de um ponto ao segmento a→b, em km (projeção local).
double _distanciaSegmentoKm(
    double lat, double lon, PontoRota a, PontoRota b) {
  final escalaLon = 111.32 * math.cos(lat * math.pi / 180);
  const escalaLat = 110.57;
  final px = (lon - a.lon) * escalaLon;
  final py = (lat - a.lat) * escalaLat;
  final bx = (b.lon - a.lon) * escalaLon;
  final by = (b.lat - a.lat) * escalaLat;
  final comprimento2 = bx * bx + by * by;
  var t = comprimento2 == 0 ? 0.0 : (px * bx + py * by) / comprimento2;
  t = t.clamp(0.0, 1.0);
  final dx = px - t * bx;
  final dy = py - t * by;
  return math.sqrt(dx * dx + dy * dy);
}

double _rumoEntre(PontoRota a, PontoRota b) {
  final dx = (b.lon - a.lon) * math.cos(a.lat * math.pi / 180);
  final dy = b.lat - a.lat;
  return (math.atan2(dx, dy) * 180 / math.pi + 360) % 360;
}

/// Menor distância (km) do ponto à linha da rota, o rumo de viagem
/// (graus) ao passar por ele e a posição ao longo da rota (km
/// desde a partida, pra ordenar as praças na ordem da viagem). O
/// rumo sai da janela de ~150 m antes e depois do ponto mais
/// próximo, não de um segmento só: segmento curto de
/// alça/entroncamento perto da praça não inverte o sentido da
/// viagem. Pura para teste.
({double distanciaKm, double rumoGraus, double posicaoKm}) proximidadeDaRota(
    double lat, double lon, List<PontoRota> geometria) {
  if (geometria.isEmpty) {
    return (distanciaKm: double.infinity, rumoGraus: 0, posicaoKm: 0);
  }
  if (geometria.length == 1) {
    return (
      distanciaKm: _distanciaKm(lat, lon, geometria[0].lat, geometria[0].lon),
      rumoGraus: 0,
      posicaoKm: 0,
    );
  }
  var melhor = double.infinity;
  var indiceMelhor = 0;
  var posicaoMelhor = 0.0;
  var acumuladoRota = 0.0;
  for (var i = 0; i + 1 < geometria.length; i++) {
    final d = _distanciaSegmentoKm(lat, lon, geometria[i], geometria[i + 1]);
    if (d < melhor) {
      melhor = d;
      indiceMelhor = i;
      posicaoMelhor = acumuladoRota;
    }
    acumuladoRota += _distanciaKm(geometria[i].lat, geometria[i].lon,
        geometria[i + 1].lat, geometria[i + 1].lon);
  }
  // Janela de rumo: caminha ~150 m pra trás e pra frente a partir
  // do trecho mais próximo e mede o rumo entre as pontas.
  const janelaKm = 0.15;
  var antes = geometria[indiceMelhor];
  var acumulado = 0.0;
  for (var i = indiceMelhor; i > 0 && acumulado < janelaKm; i--) {
    acumulado += _distanciaKm(geometria[i].lat, geometria[i].lon,
        geometria[i - 1].lat, geometria[i - 1].lon);
    antes = geometria[i - 1];
  }
  var depois = geometria[indiceMelhor + 1];
  acumulado = 0.0;
  for (var i = indiceMelhor + 1;
      i + 1 < geometria.length && acumulado < janelaKm;
      i++) {
    acumulado += _distanciaKm(geometria[i].lat, geometria[i].lon,
        geometria[i + 1].lat, geometria[i + 1].lon);
    depois = geometria[i + 1];
  }
  return (
    distanciaKm: melhor,
    rumoGraus: _rumoEntre(antes, depois),
    posicaoKm: posicaoMelhor,
  );
}

bool _rumoCompativel(double rumoRota, double rumoCobrado,
    {double toleranciaGraus = 60}) {
  var diferenca = (rumoRota - rumoCobrado).abs() % 360;
  if (diferenca > 180) diferenca = 360 - diferenca;
  return diferenca <= toleranciaGraus;
}

/// Praças da base local que a rota atravessa, na ordem da viagem.
/// Critério estrito de cruzamento: distância à linha da rota
/// (raio próprio quando a praça é de alça/ramo), rumo de viagem
/// compatível nas direcionais e grupo exclusivo resolvido — praça
/// de trajeto alternativo nunca soma com a do trajeto direto.
/// Pura para teste.
List<PracaDetectada> pracasDaBaseNaRota(
  List<PontoRota> geometria, {
  List<PracaConhecida> base = pracasConhecidas,
}) {
  final candidatas =
      <({PracaConhecida praca, double posicaoKm})>[];
  for (final praca in base) {
    final prox = proximidadeDaRota(praca.lat, praca.lon, geometria);
    if (prox.distanciaKm >
        (praca.distanciaMaximaKm ?? _distanciaMaximaBaseKm)) {
      continue;
    }
    if (praca.rumoCobradoGraus != null &&
        !_rumoCompativel(prox.rumoGraus, praca.rumoCobradoGraus!)) {
      continue;
    }
    candidatas.add((praca: praca, posicaoKm: prox.posicaoKm));
  }
  // Grupo exclusivo: fica só a de maior prioridade (trajeto
  // direto); as demais são o outro trajeto, não esta rota.
  final vencedoraPorGrupo = <String, PracaConhecida>{};
  for (final c in candidatas) {
    final grupo = c.praca.grupoExclusivo;
    if (grupo == null) continue;
    final atual = vencedoraPorGrupo[grupo];
    if (atual == null || c.praca.prioridadeGrupo > atual.prioridadeGrupo) {
      vencedoraPorGrupo[grupo] = c.praca;
    }
  }
  final resultado = candidatas
      .where((c) =>
          c.praca.grupoExclusivo == null ||
          vencedoraPorGrupo[c.praca.grupoExclusivo] == c.praca)
      .toList()
    ..sort((a, b) => a.posicaoKm.compareTo(b.posicaoKm));
  return [
    for (final c in resultado)
      PracaDetectada(
        nome: c.praca.nome,
        rodovia: c.praca.rodovia,
        preco: c.praca.preco,
        fonte: 'tabela',
        lat: c.praca.lat,
        lon: c.praca.lon,
      ),
  ];
}

/// Ponto de pedágio vindo do OSM (cabine ou pórtico).
class PontoPedagioOsm {
  final double lat;
  final double lon;
  final String nome;
  final double? preco;

  /// Sentidos de viagem cobrados (tag direction do OSM, graus).
  /// Vazio = sem informação de sentido. Cabine/pórtico cujo sentido
  /// é oposto ao da viagem não é atravessado (pista contrária ou
  /// rodovia paralela no entroncamento).
  final List<double> direcoes;

  /// Verdadeiro para pórtico free flow (highway=toll_gantry):
  /// cobrança por trecho entre pórticos, consolidada num alerta só.
  final bool ehPortico;

  const PontoPedagioOsm(this.lat, this.lon, this.nome, this.preco,
      {this.direcoes = const [], this.ehPortico = false});
}

/// Tarifa de carro da tag charge do OSM ("12.60BRL/motorcar;...").
/// `null` sem tarifa; 0 = desativada/sem cobrança.
double? parseChargeOsm(String? charge) {
  if (charge == null) return null;
  for (final parte in charge.split(';')) {
    final m = RegExp(r'^\s*([\d.]+)\s*BRL\s*/\s*motorcar\s*$')
        .firstMatch(parte.trim());
    if (m != null) return double.tryParse(m.group(1)!);
  }
  return null;
}

String _nomeBaseOsm(String nome) {
  var n = nome.toLowerCase();
  n = n.replaceAll(RegExp(r'\(.*?\)'), ' ');
  n = n.replaceAll(
      RegExp(r'\b(sentido|norte|sul|leste|oeste|externo|interno|capital|'
          r'interior|pedagio|pedágio)\b'),
      ' ');
  n = n.replaceAll(RegExp(r'[-–—]\s*\d+\s*$'), ' ');
  n = n.replaceAll(RegExp(r'\s+\d+\s*$'), ' ');
  return n.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Converte a resposta do Overpass em pontos de pedágio. Pura para
/// teste. Cabine desativada (tarifa zero/descrição) fica fora.
List<PontoPedagioOsm> parseOverpassPedagios(dynamic dados) {
  final elementos = (dados is Map ? dados['elements'] : null) as List? ?? [];
  final pontos = <PontoPedagioOsm>[];
  for (final e in elementos) {
    if (e is! Map) continue;
    final tags = (e['tags'] as Map?) ?? {};
    final centro = e['center'] as Map?;
    final lat = ((e['lat'] ?? centro?['lat']) as num?)?.toDouble();
    final lon = ((e['lon'] ?? centro?['lon']) as num?)?.toDouble();
    if (lat == null || lon == null) continue;
    final descricao = '${tags['description'] ?? ''}'.toLowerCase();
    if (descricao.contains('desativad')) continue;
    final preco = parseChargeOsm(tags['charge'] as String?);
    if (preco == 0) continue;
    final nome = ((tags['note'] ?? tags['name'] ?? '') as String).trim();
    // Sentido(s) de viagem cobrados: "172", "68;248", "NE"...
    final direcoes = <double>[];
    for (final parte in '${tags['direction'] ?? ''}'.split(';')) {
      final graus = double.tryParse(parte.trim());
      if (graus != null) direcoes.add(graus % 360);
    }
    pontos.add(PontoPedagioOsm(
      lat,
      lon,
      nome,
      preco,
      direcoes: direcoes,
      ehPortico: tags['highway'] == 'toll_gantry',
    ));
  }
  return pontos;
}

/// Combina base local + pontos do OSM: praça da base entra com o
/// preço da tabela; ponto do OSM longe de qualquer praça da base
/// vira praça detectada (com tarifa do OSM se houver, senão sem
/// preço = alerta). Cabines da mesma praça (dois sentidos, várias
/// cabines) contam uma vez. Só entra ponto que a rota realmente
/// atravessa: sobre a geometria (≤45 m) e com sentido compatível
/// com o da viagem — cabine de pista oposta ou de rodovia paralela
/// no entroncamento fica fora, sem nem alertar. Pórticos free flow
/// atravessados consolidam num item só. Pura para teste.
ResultadoPedagios combinarDeteccao(
  List<PontoRota> geometria,
  List<PontoPedagioOsm> pontosOsm, {
  bool verificacaoCompleta = true,
  List<PracaConhecida> base = pracasConhecidas,
}) {
  final daBase = pracasDaBaseNaRota(geometria, base: base);
  final resultado = [...daBase];
  // Agrupa pontos do OSM na rota por nome-base próximo; sem nome,
  // por proximidade entre si.
  final grupos = <({String chave, double lat, double lon, List<PontoPedagioOsm> pontos})>[];
  final porticos = <PontoPedagioOsm>[];
  for (final ponto in pontosOsm) {
    final prox = proximidadeDaRota(ponto.lat, ponto.lon, geometria);
    if (prox.distanciaKm > _distanciaMaximaOsmKm) continue;
    // Sentido oposto ao da viagem: pista contrária ou rodovia
    // paralela — a rota não atravessa, não entra nem como alerta.
    if (ponto.direcoes.isNotEmpty &&
        !ponto.direcoes.any((d) =>
            _rumoCompativel(prox.rumoGraus, d, toleranciaGraus: 75))) {
      continue;
    }
    // Cabine de praça da base local: quem decide é a base (preço
    // da tabela quando entra; fora quando o critério estrito
    // excluiu — ex.: Paulínia B abeam do trajeto direto, ou praça
    // do sentido oposto). O OSM não ressuscita praça excluída.
    final coberta = base.any((praca) =>
        _distanciaKm(ponto.lat, ponto.lon, praca.lat, praca.lon) <= 0.3);
    if (coberta) continue;
    if (ponto.ehPortico) {
      porticos.add(ponto);
      continue;
    }
    final chave = _nomeBaseOsm(ponto.nome);
    var entrou = false;
    for (var i = 0; i < grupos.length; i++) {
      final g = grupos[i];
      final perto = _distanciaKm(ponto.lat, ponto.lon, g.lat, g.lon) <= 1.2;
      final mesmoNome = chave.isNotEmpty && chave == g.chave;
      if (perto && (mesmoNome || chave.isEmpty || g.chave.isEmpty)) {
        grupos[i] = (
          chave: g.chave.isEmpty ? chave : g.chave,
          lat: g.lat,
          lon: g.lon,
          pontos: [...g.pontos, ponto],
        );
        entrou = true;
        break;
      }
    }
    if (!entrou) {
      grupos.add((chave: chave, lat: ponto.lat, lon: ponto.lon, pontos: [ponto]));
    }
  }
  for (final g in grupos) {
    final comPreco = g.pontos.where((p) => p.preco != null).toList();
    final nomeBruto = g.pontos
        .map((p) => p.nome)
        .firstWhere((n) => n.isNotEmpty, orElse: () => '');
    final nome = nomeBruto.isEmpty
        ? 'Praça de pedágio'
        : nomeBruto
            .replaceAll(RegExp(r'\s*[-–—]\s*(sentido.*|\d+)$',
                caseSensitive: false), '')
            .replaceAll(RegExp(r'\s*\(sentido.*?\)', caseSensitive: false), '')
            .trim();
    resultado.add(PracaDetectada(
      nome: nome.isEmpty ? 'Praça de pedágio' : nome,
      preco: comPreco.isEmpty ? null : comPreco.first.preco,
      fonte: comPreco.isEmpty ? 'desconhecida' : 'osm',
      lat: g.lat,
      lon: g.lon,
    ));
  }
  // Pórticos free flow atravessados: um item só. Com tarifa simples
  // em todos (cobrança por pórtico), soma; sem tarifa conhecida
  // (cobrança por trecho, ex. Dutra expressa), alerta único sem
  // preço — nunca a lista de pórticos.
  if (porticos.isNotEmpty) {
    // Pórticos vizinhos do mesmo ponto de cobrança contam uma vez.
    final unicos = <PontoPedagioOsm>[];
    for (final p in porticos) {
      if (!unicos.any(
          (u) => _distanciaKm(p.lat, p.lon, u.lat, u.lon) <= 0.3)) {
        unicos.add(p);
      }
    }
    final todosComPreco = unicos.every((p) => p.preco != null);
    resultado.add(PracaDetectada(
      nome: unicos.length == 1
          ? 'Pedágio free flow'
          : 'Pedágio free flow (${unicos.length} pórticos na rota)',
      preco: todosComPreco
          ? unicos.fold<double>(0, (soma, p) => soma + p.preco!)
          : null,
      fonte: todosComPreco ? 'osm' : 'desconhecida',
      lat: unicos.first.lat,
      lon: unicos.first.lon,
    ));
  }
  return ResultadoPedagios(resultado,
      verificacaoCompleta: verificacaoCompleta);
}

/// Buscador de JSON injetável para teste; o padrão é HTTP de verdade.
typedef BuscadorJsonPedagio = Future<dynamic> Function(Uri url);

Future<dynamic> _getJson(Uri url) async {
  const timeout = Duration(seconds: 20);
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final req = await client.getUrl(url).timeout(timeout);
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    req.headers.set(HttpHeaders.userAgentHeader,
        'ControleDiario/1.32 (app motorista; pedagios da rota)');
    final resp = await req.close().timeout(timeout);
    final body = await resp.transform(utf8.decoder).join().timeout(timeout);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Overpass respondeu ${resp.statusCode}.');
    }
    return jsonDecode(body);
  } finally {
    client.close(force: true);
  }
}

final _cachePedagios = <String, ResultadoPedagios>{};
DateTime _ultimaChamadaOverpass = DateTime.fromMillisecondsSinceEpoch(0);

/// Detecta pedágios da rota: base local sempre; OSM (Overpass) como
/// conferência, com cache por rota e espaçamento entre consultas.
/// Falha do OSM não derruba o cálculo: volta a base local com
/// [ResultadoPedagios.verificacaoCompleta] falso.
Future<ResultadoPedagios> detectarPedagios(
  List<PontoRota> geometria, {
  BuscadorJsonPedagio? buscador,
}) async {
  if (geometria.length < 2) {
    return const ResultadoPedagios([], verificacaoCompleta: false);
  }
  // Chave inclui pontos intermediários: alternativas da mesma
  // origem/destino nunca herdam os pedágios uma da outra pelo cache.
  String ponto(PontoRota p) =>
      '${p.lat.toStringAsFixed(4)},${p.lon.toStringAsFixed(4)}';
  final chave = [
    ponto(geometria.first),
    ponto(geometria[geometria.length ~/ 4]),
    ponto(geometria[geometria.length ~/ 2]),
    ponto(geometria[(geometria.length * 3) ~/ 4]),
    ponto(geometria.last),
    '${geometria.length}',
  ].join(';');
  final emCache = _cachePedagios[chave];
  if (emCache != null) return emCache;

  var minLat = geometria.first.lat, maxLat = geometria.first.lat;
  var minLon = geometria.first.lon, maxLon = geometria.first.lon;
  for (final p in geometria) {
    minLat = math.min(minLat, p.lat);
    maxLat = math.max(maxLat, p.lat);
    minLon = math.min(minLon, p.lon);
    maxLon = math.max(maxLon, p.lon);
  }
  // Margem de ~2 km em volta da rota.
  const margem = 0.02;
  final caixa = '${minLat - margem},${minLon - margem},'
      '${maxLat + margem},${maxLon + margem}';
  final consulta = '[out:json][timeout:20];('
      'node["barrier"="toll_booth"]($caixa);'
      'node["highway"="toll_gantry"]($caixa);'
      'way["highway"="toll_gantry"]($caixa);'
      ');out center tags;';
  final url = Uri.https('overpass-api.de', '/api/interpreter', {
    'data': consulta,
  });

  ResultadoPedagios resultado;
  try {
    final espera = const Duration(seconds: 1) -
        DateTime.now().difference(_ultimaChamadaOverpass);
    if (espera > Duration.zero) await Future<void>.delayed(espera);
    _ultimaChamadaOverpass = DateTime.now();
    final dados = await (buscador ?? _getJson)(url);
    resultado = combinarDeteccao(geometria, parseOverpassPedagios(dados));
  } catch (_) {
    resultado = ResultadoPedagios(pracasDaBaseNaRota(geometria),
        verificacaoCompleta: false);
  }
  _cachePedagios.remove(chave);
  _cachePedagios[chave] = resultado;
  while (_cachePedagios.length > 20) {
    _cachePedagios.remove(_cachePedagios.keys.first);
  }
  return resultado;
}
