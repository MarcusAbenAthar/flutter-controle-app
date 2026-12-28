import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../services/orcamento.dart';
import '../services/relatorios.dart';
import 'temas.dart';

/// Gráficos de Relatórios + card de resumo pra compartilhar
/// (v58, aprovado pelo Marcus 25/12). Desenho próprio leve, sem
/// biblioteca nova: número sempre junto da barra/ponto e
/// lucro/prejuízo nunca só por cor — ▲/▼ e sinal em todo valor,
/// nas cores da paleta vigente (daltonismo azul/laranja incluso).

class PontoGrafico {
  final String rotulo;
  final double liquido;
  final double bruto;
  final double gasto;
  final double appsKm;

  /// false = bucket da janela sem dia completo (lacuna): o
  /// gráfico de linha quebra aqui em vez de ligar vizinhos
  /// não consecutivos como se fossem seguidos (v75).
  final bool temDados;
  const PontoGrafico({
    required this.rotulo,
    required this.liquido,
    required this.bruto,
    required this.gasto,
    required this.appsKm,
    this.temDados = true,
  });
}

/// Pontos dos buckets da janela: bucket operacional vira
/// ponto; bucket sem dia completo vira lacuna declarada
/// (temDados=false), preservando a posição no tempo. Dia sem
/// km/importado já vem fora dos campos operacionais (v30).
List<PontoGrafico> pontosGrafico(List<PeriodoResumo> dados) => [
  for (final e in dados)
    if (e.ativo && e.ativoOperacional)
      PontoGrafico(
        rotulo: e.label,
        liquido: e.liquido,
        bruto: e.bruto,
        gasto: e.gasto,
        appsKm: e.appsKm,
      )
    else if (e.diasCompletos == 0)
      PontoGrafico(
        rotulo: e.label,
        liquido: 0,
        bruto: 0,
        gasto: 0,
        appsKm: 0,
        temDados: false,
      ),
];

String rotuloSinal(double v) =>
    v > 0 ? '▲ ${brl(v)}' : (v < 0 ? '▼ ${brl(v)}' : brl(v));

String _compacto(double v) {
  final sinal = v < 0 ? '-' : '';
  final a = v.abs();
  if (a >= 1000) return '$sinal${numeroBr(a / 1000, casas: 1)} mil';
  return numeroBr(v, casas: 0);
}

Widget _vazioGrafico(BuildContext context, String texto) => Card(
  child: Padding(
    padding: const EdgeInsets.all(20),
    child: Text(texto, style: Theme.of(context).textTheme.bodyMedium),
  ),
);

/// Barras do líquido por período com EIXO ZERO (v75):
/// positivo sobe, negativo desce da linha do zero — antes
/// barra negativa subia como positiva. Valor com ▲/▼ e
/// sinal junto de cada barra; lacuna mostra "sem dia
/// completo" em vez de barra zero disfarçada.
class GraficoLiquido extends StatelessWidget {
  final List<PontoGrafico> pontos;
  final double alturaArea;
  const GraficoLiquido({
    super.key,
    required this.pontos,
    this.alturaArea = 110,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final comDados = pontos.where((p) => p.temDados).toList();
    if (comDados.isEmpty) {
      return _vazioGrafico(
        context,
        'Sem dia completo (km lançado) nesta janela para o líquido.',
      );
    }
    final maxPos = comDados
        .map((p) => p.liquido)
        .fold(0.0, (a, v) => v > a ? v : a);
    final maxNeg = comDados
        .map((p) => -p.liquido)
        .fold(0.0, (a, v) => v > a ? v : a);
    final faixa = maxPos + maxNeg;
    // Posição do zero dentro da área (0 = topo).
    final zeroY = faixa > 0 ? alturaArea * (maxPos / faixa) : alturaArea / 2;
    double alturaBarra(double v) =>
        faixa > 0 ? (v.abs() / faixa) * alturaArea : 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Eixo zero: ▲ sobe, ▼ desce', style: tema.textTheme.bodySmall),
            const SizedBox(height: 6),
            SizedBox(
              height: alturaArea + 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: pontos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final p = pontos[i];
                  final h = math.max(alturaBarra(p.liquido), 3.0);
                  return SizedBox(
                    width: 62,
                    child: Column(
                      children: [
                        SizedBox(
                          height: alturaArea + 22,
                          child: Stack(
                            children: [
                              Positioned(
                                left: 0,
                                right: 0,
                                top: 22 + zeroY,
                                child: Divider(
                                  height: 1,
                                  color: tema.colorScheme.outline.withValues(
                                    alpha: 0.8,
                                  ),
                                ),
                              ),
                              if (p.temDados) ...[
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  top: p.liquido >= 0
                                      ? math.max(22 + zeroY - h - 18, 0)
                                      : 22 + zeroY + h + 2,
                                  child: Text(
                                    '${p.liquido > 0
                                        ? '▲'
                                        : p.liquido < 0
                                        ? '▼'
                                        : '●'} '
                                    '${_compacto(p.liquido)}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Positioned(
                                  left: 15,
                                  top: p.liquido >= 0
                                      ? 22 + zeroY - h
                                      : 22 + zeroY,
                                  child: Container(
                                    height: h,
                                    width: 32,
                                    decoration: BoxDecoration(
                                      color: p.liquido >= 0
                                          ? tema.cores.lucro
                                          : tema.cores.prejuizo,
                                      borderRadius: p.liquido >= 0
                                          ? const BorderRadius.vertical(
                                              top: Radius.circular(8),
                                            )
                                          : const BorderRadius.vertical(
                                              bottom: Radius.circular(8),
                                            ),
                                    ),
                                  ),
                                ),
                              ] else
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  top: 22 + zeroY - 16,
                                  child: Text(
                                    'sem dia\ncompleto',
                                    textAlign: TextAlign.center,
                                    style: tema.textTheme.bodySmall?.copyWith(
                                      fontSize: 9,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          p.rotulo,
                          style: tema.textTheme.bodySmall?.copyWith(
                            fontSize: 10.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Linha do R$/km dos apps por bucket da janela, valor
/// sobre cada ponto. Lacuna (bucket sem dia completo) quebra
/// a linha (v75) em vez de ligar períodos não consecutivos.
/// R$/km aqui = ganho apps ÷ km do lançamento (dia).
class GraficoRsKm extends StatelessWidget {
  final List<PontoGrafico> pontos;
  const GraficoRsKm({super.key, required this.pontos});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final validos = pontos.where((p) => p.temDados && p.appsKm > 0).toList();
    if (validos.isEmpty) {
      return _vazioGrafico(
        context,
        'Sem R\$/km dos apps nesta janela (sem dia completo com km).',
      );
    }
    const alturaArea = 90.0;
    const larguraColuna = 62.0;
    final maximo = validos.map((p) => p.appsKm).fold(0.0, math.max);
    final largura = pontos.length * (larguraColuna + 10);
    Offset centro(int i) => Offset(
      i * (larguraColuna + 10) + larguraColuna / 2,
      26 + alturaArea * (1 - (maximo > 0 ? pontos[i].appsKm / maximo : 0)),
    );
    bool valido(int i) => pontos[i].temDados && pontos[i].appsKm > 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: SizedBox(
          height: alturaArea + 58,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: math.max(largura, 200),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _LinhaRsKmPainter(
                        pontos: [
                          for (var i = 0; i < pontos.length; i++)
                            valido(i) ? centro(i) : null,
                        ],
                        cor: tema.cores.lucro,
                      ),
                    ),
                  ),
                  for (var i = 0; i < pontos.length; i++) ...[
                    if (valido(i))
                      Positioned(
                        left: i * (larguraColuna + 10),
                        top: math.max(centro(i).dy - 24, 0),
                        width: larguraColuna,
                        child: Text(
                          brl(pontos[i].appsKm),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    Positioned(
                      left: i * (larguraColuna + 10),
                      bottom: 0,
                      width: larguraColuna,
                      child: Text(
                        pontos[i].rotulo,
                        textAlign: TextAlign.center,
                        style: tema.textTheme.bodySmall?.copyWith(
                          fontSize: 10.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinhaRsKmPainter extends CustomPainter {
  /// Null = lacuna: a linha quebra e recomeça depois.
  final List<Offset?> pontos;
  final Color cor;
  const _LinhaRsKmPainter({required this.pontos, required this.cor});

  @override
  void paint(Canvas canvas, Size size) {
    if (pontos.isEmpty) return;
    final linha = Paint()
      ..color = cor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    Offset? anterior;
    for (final p in pontos) {
      if (p == null) {
        anterior = null;
        continue;
      }
      if (anterior != null) canvas.drawLine(anterior, p, linha);
      canvas.drawCircle(p, 4.5, Paint()..color = cor);
      anterior = p;
    }
  }

  @override
  bool shouldRepaint(_LinhaRsKmPainter old) =>
      old.pontos != pontos || old.cor != cor;
}

/// Bruto × gasto empilhado: barra = bruto, dividida em gasto
/// (embaixo) + líquido (em cima), cada parcela rotulada.
/// Líquido negativo: barra é o gasto e o ▼ mostra o prejuízo.
class GraficoBrutoGasto extends StatelessWidget {
  final List<PontoGrafico> pontos;
  const GraficoBrutoGasto({super.key, required this.pontos});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final comDados = pontos.where((p) => p.temDados).toList();
    if (comDados.isEmpty) {
      return _vazioGrafico(
        context,
        'Sem bruto/gasto nesta janela (sem dia completo).',
      );
    }
    const alturaArea = 110.0;
    final maximo = comDados
        .map((p) => math.max(p.bruto, p.gasto))
        .fold(0.0, math.max);
    double escala(double v) => maximo > 0 ? (v / maximo) * alturaArea : 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 16,
              children: [
                _legenda(tema.cores.lucro, 'Líquido (quando positivo)'),
                _legenda(tema.cores.prejuizo, 'Gasto'),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: alturaArea + 74,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: pontos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final p = pontos[i];
                  final hGasto = escala(p.gasto);
                  final hLiquido = p.liquido > 0 ? escala(p.liquido) : 0.0;
                  return SizedBox(
                    width: 66,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          'Bruto ${_compacto(p.bruto)}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        if (hLiquido > 0)
                          Container(
                            height: math.max(hLiquido, 3),
                            width: 32,
                            decoration: BoxDecoration(
                              color: tema.cores.lucro,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(8),
                              ),
                            ),
                          ),
                        Container(
                          height: math.max(hGasto, 3),
                          width: 32,
                          decoration: BoxDecoration(
                            color: tema.cores.prejuizo,
                            borderRadius: hLiquido > 0
                                ? BorderRadius.zero
                                : const BorderRadius.vertical(
                                    top: Radius.circular(8),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${p.liquido >= 0 ? '▲' : '▼'} '
                          '${_compacto(p.liquido)} líq. · '
                          'gasto ${_compacto(p.gasto)}',
                          style: const TextStyle(fontSize: 9.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          p.rotulo,
                          style: tema.textTheme.bodySmall?.copyWith(
                            fontSize: 10.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legenda(Color cor, String texto) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: cor,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 6),
      Text(
        texto,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ],
  );
}

/// Card do resumo pra compartilhar como imagem (WhatsApp):
/// tema vigente, total líquido em destaque, barras do líquido
/// e linha do R$/km dos últimos períodos, número junto de tudo.
/// Tamanho lógico 360×450; captura em pixelRatio 3 = 1080×1350.
class CardResumoImagem extends StatelessWidget {
  /// Janela com datas (ex.: "Dezembro/2026 (01–28/dez)").
  final String intervalo;
  final double liquidoTotal;
  final double brutoTotal;
  final double gastoTotal;
  final double kmTotal;
  final List<PontoGrafico> pontos;
  const CardResumoImagem({
    super.key,
    required this.intervalo,
    required this.liquidoTotal,
    required this.brutoTotal,
    required this.gastoTotal,
    required this.kmTotal,
    required this.pontos,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ultimos = pontos.length > 7
        ? pontos.sublist(pontos.length - 7)
        : pontos;
    return Container(
      width: 360,
      height: 450,
      color: tema.scaffoldBackgroundColor,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Controle — resumo',
            style: tema.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(intervalo, style: tema.textTheme.bodyMedium),
          const SizedBox(height: 10),
          Text(
            'Líquido da janela (só dias com km lançado)',
            style: tema.textTheme.bodyMedium,
          ),
          Text(
            rotuloSinal(liquidoTotal),
            style: tema.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: liquidoTotal >= 0 ? tema.cores.lucro : tema.cores.prejuizo,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 320,
                child: GraficoLiquido(pontos: ultimos, alturaArea: 62),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (pontos.length > 7)
            Text(
              'Barras: últimos 7 de ${pontos.length} pontos da janela',
              style: tema.textTheme.bodySmall,
            ),
          Text(
            'Bruto ${brl(brutoTotal)} · Gasto ${brl(gastoTotal)} · '
            '${numeroBr(kmTotal, casas: 0)} km',
            style: tema.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (ultimos.isNotEmpty)
            Text(
              'R\$/km apps (apps ÷ km do dia): '
              '${ultimos.where((p) => p.temDados).map((p) => brl(p.appsKm)).join(' · ')}',
              style: tema.textTheme.bodyMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}

String textoResumo({
  required String intervalo,
  required double liquidoTotal,
  required double brutoTotal,
  required double gastoTotal,
  required double kmTotal,
  required List<PontoGrafico> pontos,
}) {
  final linhas = <String>[
    'Controle — resumo ($intervalo)',
    'Líquido (só dias com km lançado): ${rotuloSinal(liquidoTotal)}',
    'Bruto: ${brl(brutoTotal)} · Gasto: ${brl(gastoTotal)} · '
        '${numeroBr(kmTotal, casas: 0)} km',
    for (final p in pontos)
      if (p.temDados)
        '${p.rotulo}: ${rotuloSinal(p.liquido)} · '
            'R\$/km apps ${brl(p.appsKm)}'
      else
        '${p.rotulo}: sem dia completo',
  ];
  return linhas.join('\n');
}

/// Captura o card (RepaintBoundary) em PNG 1080×1350 e abre o
/// compartilhamento do Android. Sem dependência nova: canal
/// nativo próprio grava no cache e usa FileProvider existente.
Future<bool> compartilharCardResumo(
  GlobalKey chave, {
  required String texto,
}) async {
  final contexto = chave.currentContext;
  if (contexto == null) return false;
  final fronteira = contexto.findRenderObject() as RenderRepaintBoundary?;
  if (fronteira == null) return false;
  final imagem = await fronteira.toImage(pixelRatio: 3);
  final dados = await imagem.toByteData(format: ui.ImageByteFormat.png);
  if (dados == null) return false;
  final bytes = dados.buffer.asUint8List();
  const canal = MethodChannel('br.com.marcusaben.controle/arquivos');
  final ok = await canal.invokeMethod<bool>('compartilharImagem', {
    'bytes': bytes,
    'texto': texto,
  });
  return ok ?? false;
}
