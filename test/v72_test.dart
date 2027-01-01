import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/services/repository.dart';
import 'package:controle/services/voz_parser.dart';

// v72 — itens 1, 2 e 3 da análise estática de 27/12/2026.
// 1) voz com separador de milhar; 2) fila nativa sem perda
// silenciosa (espiar + confirmar só depois de gravar);
// 3) processamento único sob concorrência + escritas do
// repositório serializadas. Nenhuma regra de leitura muda.

class _RepoFake extends ControleRepository {
  final List<Corrida> corridas = [];
  double bruto = 0;
  int registros = 0;
  int falhasParaInjetar = 0;
  Duration atrasoListar = Duration.zero;

  @override
  Future<List<Corrida>> listarTodasCorridas() async {
    if (atrasoListar > Duration.zero) {
      await Future<void>.delayed(atrasoListar);
    }
    return List.of(corridas);
  }

  @override
  Future<void> registrarCorridaAutomatica(Corrida c) async {
    registros++;
    if (falhasParaInjetar > 0) {
      falhasParaInjetar--;
      throw StateError('falha simulada no meio da gravação');
    }
    final idx = corridas.indexWhere((e) => e.id == c.id);
    final anterior = idx >= 0 ? corridas[idx].valorConfirmado : 0.0;
    if (idx >= 0) {
      corridas[idx] = c;
    } else {
      corridas.add(c);
    }
    bruto += c.valorConfirmado - anterior;
  }

  @override
  Future<void> excluirCorrida(Corrida c) async {
    corridas.removeWhere((e) => e.id == c.id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const canalLeitura = MethodChannel(
    'br.com.marcusaben.controle/leitura_corrida',
  );
  const canalStorage = MethodChannel('br.com.marcusaben.controle/storage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  group('item 1 — voz com separador de milhar', () {
    test('"lança 1.250,50 no Uber" → 1250.50', () {
      expect(
        interpretarComando('lança 1.250,50 no Uber').valor,
        closeTo(1250.50, 0.001),
      );
    });
    test('"lança 2.000,00" → 2000 (não zero)', () {
      expect(interpretarComando('lança 2.000,00').valor, closeTo(2000, 0.001));
    });
    test('"lança 1250,50" continua 1250.50', () {
      expect(
        interpretarComando('lança 1250,50').valor,
        closeTo(1250.50, 0.001),
      );
    });
    test('"lança 1.250" sem centavos → 1250', () {
      expect(interpretarComando('lança 1.250').valor, closeTo(1250, 0.001));
    });
    test('casos existentes intactos: 52,15 e 52.15', () {
      expect(
        interpretarComando('lança 52,15 no Uber').valor,
        closeTo(52.15, 0.001),
      );
      expect(
        interpretarComando('lança 52.15 no Uber').valor,
        closeTo(52.15, 0.001),
      );
    });
  });

  group('itens 2 e 3 — fila e concorrência', () {
    // Fila nativa simulada com a semântica real: drenarFila
    // esvazia (comportamento antigo), espiarFila só lê,
    // confirmarFila remove só os eventos confirmados.
    late List<Map<String, dynamic>> filaNativa;
    late List<String> diagnosticos;
    late Map<String, String> storage;
    late int aberturasProcessamento;

    Map<String, dynamic> evento(DateTime quando, List<String> textos) => {
      'quando': quando.millisecondsSinceEpoch,
      'pacote': 'com.app99.driver',
      'textos': textos,
    };

    List<String> card99() => [
      'Nova solicitação',
      '99Pop',
      'R\$ 18,40',
      '2,5 km',
      '8 min',
      '7,3 km',
      '18 min',
      'Jardim Amanda, Hortolândia - SP',
      'Taquaral, Campinas - SP',
      'Aceitar',
      'Recusar',
    ];

    setUp(() {
      final t0 = DateTime.now().subtract(const Duration(minutes: 5));
      filaNativa = [
        evento(t0, card99()),
        evento(t0.add(const Duration(seconds: 20)), ['Corrida aceita']),
      ];
      diagnosticos = [];
      storage = {};
      aberturasProcessamento = 0;
      messenger.setMockMethodCallHandler(canalLeitura, (call) async {
        switch (call.method) {
          case 'estadoLeitor':
            aberturasProcessamento++;
            return <String, dynamic>{
              'monitoramentoLigado': false,
              'versaoEtiqueta': '(v72 • 1.66.0)',
            };
          case 'drenarFila':
            final raw = jsonEncode(filaNativa);
            filaNativa = [];
            return raw;
          case 'espiarFila':
            return jsonEncode(filaNativa);
          case 'confirmarFila':
            final confirmados =
                jsonDecode((call.arguments as Map)['eventos'] as String)
                    as List<dynamic>;
            for (final c in confirmados) {
              final m = c as Map<String, dynamic>;
              filaNativa.removeWhere(
                (e) => e['quando'] == m['quando'] && e['pacote'] == m['pacote'],
              );
            }
            return null;
          case 'registrarDiagnostico':
            diagnosticos.add((call.arguments as Map)['texto'] as String);
            return null;
          default:
            return null;
        }
      });
      messenger.setMockMethodCallHandler(canalStorage, (call) async {
        final args = call.arguments as Map;
        if (call.method == 'get') return storage[args['key']];
        if (call.method == 'set') {
          storage[args['key'] as String] = args['value'] as String;
        }
        if (call.method == 'setMany') {
          (args['values'] as Map).forEach((k, v) {
            storage[k as String] = v as String;
          });
        }
        return null;
      });
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(canalLeitura, null);
      messenger.setMockMethodCallHandler(canalStorage, null);
    });

    test(
      'item 2: falha no meio não perde o lote nem duplica ao reprocessar',
      () async {
        final repo = _RepoFake()..falhasParaInjetar = 1;
        final servico = ServicoLeituraCorrida();

        await servico.processarFilaDetalhado(repo);
        // O lote continua na fila nativa (nada foi confirmado)
        // e o erro ficou registrado com sigla ENT.
        expect(filaNativa, hasLength(2));
        expect(
          diagnosticos.any(
            (d) => d.contains('sigla=ENT') && d.contains('erro-interno'),
          ),
          isTrue,
        );

        await servico.processarFilaDetalhado(repo);
        expect(filaNativa, isEmpty);
        expect(repo.corridas, hasLength(1));
        expect(repo.corridas.single.valor, closeTo(18.40, 0.001));
        // v75: aceita/rascunho com valor capturado fica FORA do
        // bruto confirmado até fechar (bloqueador 28/12).
        expect(repo.bruto, 0);
      },
    );

    test('item 3: chamadas simultâneas = um processamento só', () async {
      final repo = _RepoFake()..atrasoListar = const Duration(milliseconds: 50);
      final servico = ServicoLeituraCorrida();

      final f1 = servico.processarFilaDetalhado(repo);
      final f2 = ServicoLeituraCorrida().processarFilaDetalhado(repo);
      final f3 = servico.processarFila(repo);
      final resultados = [await f1, await f2];
      await f3;

      expect(aberturasProcessamento, 1);
      expect(repo.registros, 1);
      expect(repo.corridas, hasLength(1));
      expect(repo.bruto, 0); // v75: rascunho fora do bruto
      expect(filaNativa, isEmpty);
      expect(resultados[0].anotadas, hasLength(1));
    });
  });

  group('item 3 — escritas do repositório serializadas', () {
    test('duas gravações simultâneas não se sobrescrevem', () async {
      final dados = <String, String>{};
      messenger.setMockMethodCallHandler(canalStorage, (call) async {
        final args = call.arguments as Map;
        // Atraso na leitura força o interleave lê-altera-regrava.
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (call.method == 'get') return dados[args['key']];
        if (call.method == 'set') {
          dados[args['key'] as String] = args['value'] as String;
        }
        if (call.method == 'setMany') {
          (args['values'] as Map).forEach((k, v) {
            dados[k as String] = v as String;
          });
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(canalStorage, null));

      final repo = LocalRepository();
      Corrida corrida(String id, double valor) => Corrida(
        data: '2026-12-27',
        hora: '08:00',
        valor: valor,
        origem: '99',
        id: id,
        automatica: true,
        status: 'fechada',
        kmDestino: 5,
      );

      await Future.wait([
        repo.registrarCorridaAutomatica(corrida('a', 10)),
        repo.registrarCorridaAutomatica(corrida('b', 20)),
      ]);

      final todas = await repo.listarTodasCorridas();
      expect(todas.map((c) => c.id).toSet(), {'a', 'b'});
      final lancamentos = await repo.listarLancamentos();
      expect(lancamentos.single.bruto, closeTo(30, 0.001));
    });
  });

  group('item A — deslocamento não é valor de corrida (log 15:46)', () {
    test('card lista 99 OCR: 12,90 confirmado, 3,34 deslocamento fora', () {
      final l = interpretarTela('com.app99.driver', [
        'Valor lido da tela',
        'Opções de corridas',
        '99Pop',
        'R\$ 12,90',
        'R\$ 3,34 por deslocamento incl.',
        '5 min (2,5 km)',
        '12 min (6,0 km)',
        'Escolher',
      ]);
      expect(l, isNotNull);
      expect(l!.valor, closeTo(12.90, 0.001));
      expect(l.valoresCandidatos, isNot(contains(3.34)));
      expect(l.kmDestino, greaterThan(0));
    });

    test('aceite nasce com 12,90 e km, sem reajuste a confirmar', () {
      final t0 = DateTime(2026, 12, 26, 15, 46);
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          EventoLeitura(
            quando: t0,
            pacote: 'com.app99.driver',
            textos: [
              'Valor lido da tela',
              'Opções de corridas',
              '99Pop',
              'R\$ 12,90',
              'R\$ 3,34 por deslocamento incl.',
              '5 min (2,5 km)',
              '12 min (6,0 km)',
              'Escolher',
            ],
          ),
          EventoLeitura(
            quando: t0.add(const Duration(seconds: 30)),
            pacote: 'com.app99.driver',
            textos: ['Corrida aceita'],
          ),
        ],
      );
      expect(r.tocadas, hasLength(1));
      expect(r.tocadas.single.valor, closeTo(12.90, 0.001));
      expect(r.tocadas.single.kmDestino, greaterThan(0));
      expect(r.tocadas.single.reajusteAConfirmar, isFalse);
    });
  });

  group('item B — mesma aparição não engole card novo', () {
    test('captura anterior sem valor: não pula', () {
      expect(
        DetectorOferta.devePularMesmaAparicao(
          assinaturaIgual: true,
          gapMs: 3000,
          ultimaCapturaRendeuValor: false,
          houveFaseForteEntreCapturas: false,
        ),
        isFalse,
      );
    });
    test('fase forte entre capturas: não pula', () {
      expect(
        DetectorOferta.devePularMesmaAparicao(
          assinaturaIgual: true,
          gapMs: 3000,
          ultimaCapturaRendeuValor: true,
          houveFaseForteEntreCapturas: true,
        ),
        isFalse,
      );
    });
    test('mesmo card contínuo com valor já lido: pula', () {
      expect(
        DetectorOferta.devePularMesmaAparicao(
          assinaturaIgual: true,
          gapMs: 3000,
          ultimaCapturaRendeuValor: true,
          houveFaseForteEntreCapturas: false,
        ),
        isTrue,
      );
    });
    test('silêncio >= 10s: não pula', () {
      expect(
        DetectorOferta.devePularMesmaAparicao(
          assinaturaIgual: true,
          gapMs: 10000,
          ultimaCapturaRendeuValor: true,
          houveFaseForteEntreCapturas: false,
        ),
        isFalse,
      );
    });
  });
  group('timestamp da corrida nos relatórios', () {
    test('prioriza inicioMs sobre data e hora legadas', () {
      final instante = DateTime(2026, 12, 27, 8, 15);
      final corrida = Corrida(
        data: '2026-12-26',
        hora: '23:59',
        valor: 18.40,
        inicioMs: instante.millisecondsSinceEpoch,
      );

      expect(quandoCorrida(corrida), instante);
    });

    test('usa data e hora quando inicioMs não existe', () {
      final corrida = Corrida(data: '2026-12-27', hora: '08:15', valor: 18.40);

      expect(quandoCorrida(corrida), DateTime(2026, 12, 27, 8, 15));
    });

    test('retorna null para data legada inválida', () {
      final corrida = Corrida(
        data: 'data-invalida',
        hora: '08:15',
        valor: 18.40,
      );

      expect(quandoCorrida(corrida), isNull);
    });
  });
}
