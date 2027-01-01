import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/pedagios.dart';

/// Mapa do trajeto do Orçamento (pedido do Marcus, 25/12): tiles
/// gratuitos do OpenStreetMap, sem chave e sem Google, com a linha
/// da rota selecionada, origem/destino e as praças de pedágio só
/// daquela rota. Trocar de rota redesenha.
///
/// Política de uso dos tiles do OSM respeitada: atribuição visível
/// sempre, User-Agent identificado, só os tiles da área visível
/// (teto de [_maxTiles] por desenho, zoom ajustado à rota), cache
/// de imagens do Flutter e nada de pré-busca em massa. Se os tiles
/// não carregarem (sem rede), a linha e os marcadores aparecem
/// sobre fundo neutro — o orçamento não depende do mapa.
class MapaRota extends StatefulWidget {
  final List<PontoRota> geometria;
  final List<PracaDetectada> pracas;

  const MapaRota({super.key, required this.geometria, required this.pracas});

  @override
  State<MapaRota> createState() => _MapaRotaState();
}

class _MapaRotaState extends State<MapaRota> {
  bool _aberto = true;

  @override
  Widget build(BuildContext context) {
    if (widget.geometria.length < 2) return const SizedBox.shrink();
    final tema = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _aberto = !_aberto),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              child: Row(
                children: [
                  Icon(Icons.map_outlined,
                      size: 20, color: tema.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Mapa do trajeto',
                        style: tema.textTheme.titleSmall),
                  ),
                  Icon(_aberto
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down),
                ],
              ),
            ),
          ),
          if (_aberto)
            SizedBox(
              height: 220,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _PintorMapa(
                        geometria: widget.geometria,
                        pracas: widget.pracas,
                        corLinha: tema.colorScheme.primary,
                        corFundo: tema.colorScheme.surfaceContainerHighest,
                        corMarcador: tema.colorScheme.primary,
                        corDestino: tema.colorScheme.error,
                        corPedagio: tema.colorScheme.tertiary,
                        aoCarregarTile: () {
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
                  ),
                  Positioned(
                    right: 6,
                    bottom: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: tema.colorScheme.surface
                            .withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '© OpenStreetMap',
                        style: tema.textTheme.labelSmall,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Teto de tiles por desenho: rota longa usa zoom menor em vez de
/// baixar a cidade inteira.
const _maxTiles = 24;
const _tamanhoTile = 256.0;

/// Projeção Web Mercator em pixels globais no zoom dado. Pura para
/// teste.
({double x, double y}) projetarMercator(double lat, double lon, int zoom) {
  final escala = _tamanhoTile * math.pow(2, zoom).toDouble();
  final x = (lon + 180) / 360 * escala;
  final seno = math.sin(lat * math.pi / 180).clamp(-0.9999, 0.9999);
  final y = (0.5 - math.log((1 + seno) / (1 - seno)) / (4 * math.pi)) * escala;
  return (x: x, y: y);
}

/// Maior zoom em que a rota inteira cabe na área, respeitando o
/// teto de tiles. Pura para teste.
int zoomParaRota(List<PontoRota> geometria, Size area) {
  var minLat = geometria.first.lat, maxLat = geometria.first.lat;
  var minLon = geometria.first.lon, maxLon = geometria.first.lon;
  for (final p in geometria) {
    minLat = math.min(minLat, p.lat);
    maxLat = math.max(maxLat, p.lat);
    minLon = math.min(minLon, p.lon);
    maxLon = math.max(maxLon, p.lon);
  }
  for (var zoom = 16; zoom >= 5; zoom--) {
    final a = projetarMercator(maxLat, minLon, zoom);
    final b = projetarMercator(minLat, maxLon, zoom);
    final largura = (b.x - a.x).abs();
    final altura = (b.y - a.y).abs();
    final tilesX = (largura / _tamanhoTile).ceil() + 1;
    final tilesY = (altura / _tamanhoTile).ceil() + 1;
    if (largura <= area.width * 0.92 &&
        altura <= area.height * 0.92 &&
        tilesX * tilesY <= _maxTiles) {
      return zoom;
    }
  }
  return 5;
}

class _PintorMapa extends CustomPainter {
  final List<PontoRota> geometria;
  final List<PracaDetectada> pracas;
  final Color corLinha;
  final Color corFundo;
  final Color corMarcador;
  final Color corDestino;
  final Color corPedagio;
  final VoidCallback aoCarregarTile;

  _PintorMapa({
    required this.geometria,
    required this.pracas,
    required this.corLinha,
    required this.corFundo,
    required this.corMarcador,
    required this.corDestino,
    required this.corPedagio,
    required this.aoCarregarTile,
  });

  // Cache de tiles em memória (imagem decodificada), com teto.
  static final _tiles = <String, ImageStreamListener>{};
  static final _imagens = <String, ImageInfo>{};

  void _pedirTile(int zoom, int x, int y) {
    final chave = '$zoom/$x/$y';
    if (_imagens.containsKey(chave) || _tiles.containsKey(chave)) return;
    if (_tiles.length > 120) {
      _tiles.clear();
      _imagens.clear();
    }
    final provedor = NetworkImage(
      'https://tile.openstreetmap.org/$zoom/$x/$y.png',
      headers: const {
        'User-Agent': 'ControleDiario/1.45 (app motorista; mapa do orcamento)',
      },
    );
    final stream = provedor.resolve(ImageConfiguration.empty);
    late ImageStreamListener ouvinte;
    ouvinte = ImageStreamListener((info, _) {
      _imagens[chave] = info;
      aoCarregarTile();
    }, onError: (_, _) {
      _tiles.remove(chave);
    });
    _tiles[chave] = ouvinte;
    stream.addListener(ouvinte);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = corFundo);
    final zoom = zoomParaRota(geometria, size);
    var minLat = geometria.first.lat, maxLat = geometria.first.lat;
    var minLon = geometria.first.lon, maxLon = geometria.first.lon;
    for (final p in geometria) {
      minLat = math.min(minLat, p.lat);
      maxLat = math.max(maxLat, p.lat);
      minLon = math.min(minLon, p.lon);
      maxLon = math.max(maxLon, p.lon);
    }
    final cantoA = projetarMercator(maxLat, minLon, zoom);
    final cantoB = projetarMercator(minLat, maxLon, zoom);
    final centroX = (cantoA.x + cantoB.x) / 2;
    final centroY = (cantoA.y + cantoB.y) / 2;
    Offset naTela(double lat, double lon) {
      final p = projetarMercator(lat, lon, zoom);
      return Offset(
          p.x - centroX + size.width / 2, p.y - centroY + size.height / 2);
    }

    // Tiles da área visível.
    final origemX = centroX - size.width / 2;
    final origemY = centroY - size.height / 2;
    final tileMinX = (origemX / _tamanhoTile).floor();
    final tileMaxX = ((origemX + size.width) / _tamanhoTile).floor();
    final tileMinY = (origemY / _tamanhoTile).floor();
    final tileMaxY = ((origemY + size.height) / _tamanhoTile).floor();
    final maxTile = math.pow(2, zoom).toInt() - 1;
    var pedidos = 0;
    for (var tx = tileMinX; tx <= tileMaxX && pedidos < _maxTiles; tx++) {
      for (var ty = tileMinY; ty <= tileMaxY && pedidos < _maxTiles; ty++) {
        if (ty < 0 || ty > maxTile) continue;
        final x = ((tx % (maxTile + 1)) + maxTile + 1) % (maxTile + 1);
        pedidos++;
        _pedirTile(zoom, x, ty);
        final imagem = _imagens['$zoom/$x/$ty'];
        if (imagem != null) {
          canvas.drawImageRect(
            imagem.image,
            Rect.fromLTWH(0, 0, imagem.image.width.toDouble(),
                imagem.image.height.toDouble()),
            Rect.fromLTWH(tx * _tamanhoTile - origemX,
                ty * _tamanhoTile - origemY, _tamanhoTile, _tamanhoTile),
            Paint()..filterQuality = FilterQuality.medium,
          );
        }
      }
    }

    // Linha da rota: contorno claro embaixo pra ler sobre o mapa
    // nos dois temas, cor do tema por cima.
    final caminho = Path();
    for (var i = 0; i < geometria.length; i++) {
      final o = naTela(geometria[i].lat, geometria[i].lon);
      if (i == 0) {
        caminho.moveTo(o.dx, o.dy);
      } else {
        caminho.lineTo(o.dx, o.dy);
      }
    }
    canvas.drawPath(
      caminho,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      caminho,
      Paint()
        ..color = corLinha
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    void marcador(Offset centro, Color cor, double raio) {
      canvas.drawCircle(centro, raio + 2, Paint()..color = Colors.white);
      canvas.drawCircle(centro, raio, Paint()..color = cor);
    }

    // Praças de pedágio só desta rota.
    for (final praca in pracas) {
      if (praca.lat == null || praca.lon == null) continue;
      final o = naTela(praca.lat!, praca.lon!);
      marcador(o, corPedagio, 6);
      final texto = TextPainter(
        text: TextSpan(
          text: praca.nome,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Colors.black87,
            backgroundColor: Color(0xCCFFFFFF),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      texto.paint(canvas, o + const Offset(8, -6));
    }
    marcador(naTela(geometria.first.lat, geometria.first.lon), corMarcador, 7);
    marcador(naTela(geometria.last.lat, geometria.last.lon), corDestino, 7);
  }

  @override
  bool shouldRepaint(_PintorMapa antigo) =>
      antigo.geometria != geometria ||
      antigo.pracas != pracas ||
      antigo.corLinha != corLinha;
}
