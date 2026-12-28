import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/backup.dart';
import 'package:controle/services/diagnostico_detalhado.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v22: depurador de tela TEMPORÁRIO — palavras do Marcus
/// (23/12): "Não mascare nada, exiba tudo, é como se fosse um
/// depurador, um dump. Deixa registrar, mas quando resolver o
/// problema, a gente impede o registro. Não registrar em banco,
/// registrar em log." Dump completo sem máscara só em arquivo
/// de log local; registro permanente de corrida continua sem
/// nome/endereço; log resumido antigo continua mascarado.
void main() {
  List<NoArvoreDiagnostico> arvoreUber() => const [
        NoArvoreDiagnostico(
            profundidade: 0,
            classe: 'android.widget.FrameLayout',
            largura: 1080,
            altura: 2400),
        NoArvoreDiagnostico(
            profundidade: 1,
            classe: 'android.widget.TextView',
            x: 40,
            y: 120,
            largura: 600,
            altura: 60,
            texto: 'Entrega ⸱ Comfort'),
        NoArvoreDiagnostico(
            profundidade: 1,
            classe: 'android.widget.TextView',
            x: 40,
            y: 200,
            largura: 600,
            altura: 60,
            texto: 'Destino de Gabriel Silva'),
        NoArvoreDiagnostico(
            profundidade: 2,
            classe: 'android.widget.TextView',
            x: 40,
            y: 280,
            largura: 400,
            altura: 50,
            texto: '19 min • 8,0 km'),
        NoArvoreDiagnostico(
            profundidade: 2,
            classe: 'android.widget.TextView',
            x: 40,
            y: 340,
            largura: 800,
            altura: 50,
            texto: 'Rua das Flores, 123 - Centro, Campinas - SP'),
        NoArvoreDiagnostico(
            profundidade: 1,
            classe: 'android.widget.Button',
            x: 40,
            y: 2100,
            largura: 1000,
            altura: 140,
            texto: 'Finalizar',
            descricao: 'Finalizar viagem',
            idRecurso: 'btn_finalizar',
            clicavel: true),
      ];

  group('dump sem máscara (só log local temporário)', () {
    test('hierarquia, classe, posição, textos e desc como estão',
        () {
      final quando = DateTime(2026, 12, 23, 7, 39, 45);
      final texto = formatarSnapshotDiagnostico(
        quando: quando,
        pacote: 'com.ubercab.driver',
        fase: 'andamento',
        nos: arvoreUber(),
      );
      expect(texto,
          contains('=== ${quando.millisecondsSinceEpoch} 23/12 '
              '07:39:45 com.ubercab.driver [andamento] (6 nós) ==='));
      expect(texto, contains('FrameLayout [0,0 1080x2400]'));
      expect(texto, contains('  TextView [40,120 600x60]'));
      expect(texto, contains('texto="Entrega ⸱ Comfort"'));
      expect(texto, contains('    TextView [40,280 400x50]'));
      expect(texto, contains('texto="19 min • 8,0 km"'));
      expect(texto, contains('Button [40,2100 1000x140] clicável'));
      expect(texto, contains('id=btn_finalizar'));
      expect(texto, contains('desc="Finalizar viagem"'));
      // Dump exibe tudo, como o Marcus autorizou neste modo.
      expect(texto, contains('texto="Destino de Gabriel Silva"'));
      expect(texto,
          contains('texto="Rua das Flores, 123 - Centro, '
              'Campinas - SP"'));
    });
  });

  group('registro permanente não muda', () {
    test('parser continua sem nome/endereço; oferta é card (v40)',
        () {
      final oferta = interpretarTela('com.ubercab.driver', [
        'Viagem encontrada',
        'UberX',
        'R\$ 6,05',
        'Aceitar',
        'Recusar',
      ]);
      expect(oferta, isNotNull);
      expect(oferta!.fase, FaseCorrida.oferta);
      final andamento = interpretarTela('com.ubercab.driver', [
        'Entrega ⸱ Comfort',
        'Destino de [nome]',
        '19 min',
        '8,0 km',
        'Solicitações pausadas',
      ]);
      expect(andamento, isNotNull);
      expect(andamento!.categoria, 'Comfort');
      expect(andamento.valor, 0);
      expect(andamento.bairroDestino, isEmpty);
    });

    test('log resumido antigo continua mascarado', () {
      expect(mascararLinha('Destino de Gabriel Silva'),
          'Destino de [nome]');
      expect(mascararLinha('Rua das Flores, 123 - Centro'),
          '[endereco oculto]');
    });

    test('backup não carrega dump nem diagnóstico', () {
      final backup = BackupDados(
        exportadoEm: DateTime(2026, 12, 23),
        lancamentos: const [
          Lancamento(data: '2026-12-23', bruto: 100, km: 50)
        ],
        corridas: const [],
        fechamentos: const [],
        config: const ConfigMotorista(),
      );
      final json = backupParaJson(backup);
      expect(json, isNot(contains('depurador')));
      expect(json, isNot(contains('diagnostico')));
      expect(json, isNot(contains('snapshot')));
      expect(json, isNot(contains('Gabriel')));
      expect(backup.toJson().keys,
          containsAll(['lancamentos', 'corridas', 'fechamentos']));
    });
  });

  group('assinatura e dedupe', () {
    test('km/min contando não muda a assinatura; tela nova muda',
        () {
      List<NoArvoreDiagnostico> tela(String tempoKm) => [
            const NoArvoreDiagnostico(
                profundidade: 1,
                classe: 'TextView',
                texto: 'Entrega ⸱ Comfort'),
            NoArvoreDiagnostico(
                profundidade: 1, classe: 'TextView', texto: tempoKm),
          ];
      final a = assinaturaTelaDiagnostico(tela('19 min • 8,0 km'));
      final b = assinaturaTelaDiagnostico(tela('12 min • 5,3 km'));
      expect(a, b);
      final c = assinaturaTelaDiagnostico(const [
        NoArvoreDiagnostico(
            profundidade: 1,
            classe: 'TextView',
            texto: 'Como foi a viagem?'),
      ]);
      expect(c, isNot(a));
      expect(hashDiagnostico(a), hashDiagnostico(b));
      expect(hashDiagnostico(a), isNot(hashDiagnostico(c)));
    });
  });

  group('interruptor do depurador (ponte nativa)', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const canal =
        MethodChannel('br.com.marcusaben.controle/leitura_corrida');
    final chamadas = <MethodCall>[];

    setUp(() {
      chamadas.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(canal, (call) async {
        chamadas.add(call);
        switch (call.method) {
          case 'diagStatus':
            return {'ligado': true, 'quantidade': 3};
          case 'diagTexto':
            return '=== 1 23/12 com.ubercab.driver [andamento] ===\n'
                'TextView texto="Destino de Gabriel Silva"';
          default:
            return null;
        }
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(canal, null);
    });

    test('desligar chama diagDefinir(false); apagar chama diagLimpar',
        () async {
      final servico = ServicoLeituraCorrida();
      await servico.definirDiagnosticoDetalhado(false);
      await servico.limparDiagnosticoDetalhado();
      expect(chamadas.map((c) => c.method),
          ['diagDefinir', 'diagLimpar']);
      expect((chamadas.first.arguments as Map)['ligado'], isFalse);
    });

    test('status e texto do log voltam como estão, sem máscara',
        () async {
      final servico = ServicoLeituraCorrida();
      final status = await servico.diagnosticoDetalhadoStatus();
      expect(status.ligado, isTrue);
      expect(status.quantidade, 3);
      final texto = await servico.textoDiagnosticoDetalhado();
      expect(texto, contains('Destino de Gabriel Silva'));
    });
  });

  group('rotação do log (144h v71, limite, tamanho)', () {
    SnapshotDiagnostico snap(int quandoMs, String hash,
            {String pacote = 'com.ubercab.driver', int tamanho = 10}) =>
        SnapshotDiagnostico(
            quandoMs: quandoMs,
            pacote: pacote,
            fase: 'andamento',
            hash: hash,
            texto: 'x' * tamanho);

    test('apaga mais velhos que 144h (v71: 3x 48h)', () {
      final agora = DateTime(2026, 12, 23, 12);
      final velho =
          agora.subtract(const Duration(hours: 145)).millisecondsSinceEpoch;
      final novo =
          agora.subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
      final podados = podarSnapshotsDiagnostico(
          [snap(velho, 'a'), snap(novo, 'b')],
          agora: agora);
      expect(podados.map((s) => s.hash), ['b']);
    });

    test('dedupe por hash fica com o mais recente', () {
      final agora = DateTime(2026, 12, 23, 12);
      final base = agora.millisecondsSinceEpoch;
      final podados = podarSnapshotsDiagnostico(
          [snap(base - 2000, 'a'), snap(base - 1000, 'b'),
           snap(base, 'a')],
          agora: agora);
      expect(podados.map((s) => s.hash), ['b', 'a']);
      expect(podados.last.quandoMs, base);
    });

    test('limite de 300 guarda os mais recentes (v71: 3x 100)', () {
      final agora = DateTime(2026, 12, 23, 12);
      final base = agora.millisecondsSinceEpoch;
      final muitos = [
        for (var i = 0; i < 330; i++) snap(base - (330 - i) * 1000, 'h$i')
      ];
      final podados = podarSnapshotsDiagnostico(muitos, agora: agora);
      expect(podados.length, maxSnapshotsDiagnostico);
      expect(podados.first.hash, 'h30');
      expect(podados.last.hash, 'h329');
    });

    test('limite de tamanho corta os mais antigos', () {
      final agora = DateTime(2026, 12, 23, 12);
      final base = agora.millisecondsSinceEpoch;
      final podados = podarSnapshotsDiagnostico(
        [
          snap(base - 3000, 'a', tamanho: 100),
          snap(base - 2000, 'b', tamanho: 100),
          snap(base - 1000, 'c', tamanho: 100),
        ],
        agora: agora,
        maxBytes: 250,
      );
      expect(podados.map((s) => s.hash), ['b', 'c']);
    });
  });
}
