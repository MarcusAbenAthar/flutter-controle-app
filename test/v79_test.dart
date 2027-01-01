import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/main.dart';
import 'package:controle/screens/telas.dart';
import 'package:controle/services/comandos.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/services/repository.dart';

import 'helpers/controle_repository_insert_if_absent_fake.dart';

/// v79 (Marcus 28/12 12:27 + revisão de Imediato da cadência):
/// barra única (azul do bruto por baixo, verde do líquido
/// sobrepondo), km manual nunca revertido, aceite rápido sem
/// card e retorno à espera antes do embarque viram cancelada,
/// contagem da voz só de confirmadas.
class _Repo extends ControleRepository
    with ControleRepositoryInsertIfAbsentFake {
  final List<Corrida> corridas;
  _Repo(this.corridas);
  @override
  Future<List<Lancamento>> listarLancamentos() async => [
    Lancamento(
      data: hojeIso(),
      bruto: 480.93,
      bonus: 50,
      km: 272.8,
      combustivel: 37.74,
    ),
  ];
  @override
  Future<void> salvarLancamento(Lancamento l) async {}
  @override
  Future<void> excluirLancamento(String data) async {}
  @override
  Future<ConfigMotorista> carregarConfig() async => const ConfigMotorista();
  @override
  Future<void> salvarConfig(ConfigMotorista c) async {}
  @override
  Future<List<Corrida>> listarCorridas(String data) async => corridas;
  @override
  Future<void> adicionarCorrida(Corrida c) async {}
  @override
  Future<List<Corrida>> listarTodasCorridas() async => corridas;
  @override
  Future<void> registrarCorridaAutomatica(Corrida c) async {}
  @override
  Future<void> excluirCorrida(Corrida c) async {}
  @override
  Future<void> restaurarCorrida(Corrida c) async {}
  @override
  Future<void> restaurarFechamento(FechamentoDia f) async {}
  @override
  Future<FechamentoDia?> fecharDia(String data, double kmFinal) async => null;
  @override
  Future<List<FechamentoDia>> listarFechamentos() async => const [];
  @override
  Future<void> limparTodosDados() async {}
}

void main() {
  setUpAll(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final canal in [
      'br.com.marcusaben.controle/storage',
      'br.com.marcusaben.controle/leitura_corrida',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(canal),
        (call) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('br.com.marcusaben.controle/voz'),
      (call) async => switch (call.method) {
        'sdkInt' => 35,
        'appFunctionsDisponivel' => false,
        _ => null,
      },
    );
  });
  const pacote99 = 'com.app99.driver';
  DateTime h(int mm, [int ss = 0]) => DateTime(2026, 12, 28, 10, mm, ss);
  int ms(int mm) => h(mm).millisecondsSinceEpoch;

  Corrida rascunho({int tempoIdaMin = 12, int atualizadaMin = 1}) => Corrida(
    data: '2026-12-28',
    hora: '10:00',
    valor: 18,
    origem: '99',
    categoria: '99Pop',
    id: 'auto-1-99',
    automatica: true,
    status: 'rascunho',
    sessaoId: 's1-99',
    kmIda: 3,
    kmDestino: 8,
    inicioMs: ms(0),
    atualizadaMs: ms(atualizadaMin),
    valorDoCard: true,
    tempoEstimadoMin: 20,
    tempoIdaMin: tempoIdaMin,
  );

  testWidgets('barra única: azul do bruto embaixo, verde do '
      'líquido sobrepondo na mesma trilha', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: temaControle(Brightness.dark),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(body: TelaLancamentos(repo: _Repo(const []))),
        ),
      ),
    );
    for (var feito = 0; feito < 1800; feito += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final barras = tester
        .widgetList<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        )
        .toList();
    expect(barras, hasLength(2));
    // Embaixo: bruto 530,93/600; por cima: líquido 493,19/600
    // com fundo transparente deixando o azul aparecer.
    expect(barras[0].color, const Color(0xFF3B82F6));
    expect(barras[0].value, closeTo(530.93 / 600, 0.001));
    expect(barras[1].backgroundColor, Colors.transparent);
    expect(barras[1].value, closeTo(493.19 / 600, 0.001));
    // Mesma posição vertical: uma barra só, não duas empilhadas.
    final pos = find
        .byType(LinearProgressIndicator)
        .evaluate()
        .map((e) => tester.getTopLeft(find.byWidget(e.widget)).dy)
        .toList();
    expect(pos[0], pos[1]);
    expect(find.text('Bruto R\$ 530,93 • 88% da meta'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('km manual nunca é revertido pela soma automática', () {
    final manual = Lancamento(
      data: '2026-12-28',
      bruto: 100,
      km: 40,
      kmManual: true,
    );
    final nova = Corrida(
      data: '2026-12-28',
      hora: '11:00',
      valor: 20,
      origem: '99',
      status: 'fechada',
      automatica: true,
      kmDestino: 55,
    );
    final r = calcularLancamentoAposCorridaAutomatica(
      atual: manual,
      anterior: null,
      nova: nova,
      kmAutomaticoAntes: 50,
      kmAutomaticoDepois: 55,
    );
    expect(r.km, 40);
    expect(r.kmManual, isTrue);
    // Sem marca, a heurística antiga continua valendo.
    final semMarca = calcularLancamentoAposCorridaAutomatica(
      atual: Lancamento(data: '2026-12-28', bruto: 100, km: 40),
      anterior: null,
      nova: nova,
      kmAutomaticoAntes: 50,
      kmAutomaticoDepois: 55,
    );
    expect(semMarca.km, 55);
    // JSON compatível: marca só aparece quando verdadeira.
    expect(manual.toJson()['kmManual'], isTrue);
    expect(
      Lancamento(data: '2026-12-28').toJson().containsKey('kmManual'),
      isFalse,
    );
    expect(Lancamento.fromJson(manual.toJson()).kmManual, isTrue);
  });

  // Motor novo (31/12, F1): toast puro repetido NUNCA cancela
  // corrida boa nem cria rascunho; cancelar exige evidência
  // positiva de corrida nova (card confirmado). Expectativa
  // antiga codificava o defeito.
  test('aceite rápido sem card antes do embarque: toast puro '
      'não cancela anterior nem separa nova', () {
    final r = processarEventosLeituraDetalhado(
      existentes: [rascunho()],
      eventos: [
        EventoLeitura(
          quando: h(3),
          pacote: pacote99,
          textos: const ['Corrida aceita'],
        ),
      ],
    );
    expect(r.tocadas.where((c) => c.status == 'cancelada'), isEmpty);
    expect(r.tocadas.where((c) => c.status == 'rascunho'), hasLength(1));
  });

  test('toast duplicado segundos depois não cancela a própria '
      'corrida', () {
    final r = processarEventosLeituraDetalhado(
      existentes: [rascunho(atualizadaMin: 0)],
      eventos: [
        EventoLeitura(
          quando: h(0, 30),
          pacote: pacote99,
          textos: const ['Corrida aceita'],
        ),
      ],
    );
    expect(r.tocadas.where((c) => c.status == 'cancelada'), isEmpty);
  });

  test('retorno à espera antes do embarque: cancelada, fora '
      'do bruto', () {
    final r = processarEventosLeituraDetalhado(
      existentes: [rascunho()],
      eventos: [
        EventoLeitura(
          quando: h(3),
          pacote: pacote99,
          textos: const [
            'Preferências de solicitações',
            'Definir meu destino',
            'Status da solicitação',
          ],
        ),
      ],
    );
    final c = r.tocadas.firstWhere((c) => c.id == 'auto-1-99');
    expect(c.status, 'cancelada');
    expect(c.valor, 18);
    expect(c.valorConfirmado, 0);
    expect(r.avisos.join('\n'), contains('corrida cancelada'));
  });

  test('espera depois do embarque plausível fecha como antes', () {
    final r = processarEventosLeituraDetalhado(
      existentes: [rascunho(tempoIdaMin: 5, atualizadaMin: 20)],
      eventos: [
        EventoLeitura(
          quando: h(25),
          pacote: pacote99,
          textos: const [
            'Preferências de solicitações',
            'Definir meu destino',
            'Status da solicitação',
          ],
        ),
      ],
    );
    final c = r.tocadas.firstWhere((c) => c.id == 'auto-1-99');
    expect(c.status, isNot('cancelada'));
  });

  test('contagem da voz só conta confirmadas', () async {
    Corrida c(String status) => Corrida(
      data: hojeIso(),
      hora: '09:00',
      valor: 10,
      origem: '99',
      status: status,
      automatica: true,
    );
    final repo = _Repo([
      c('fechada'),
      c('fechada'),
      c('cancelada'),
      c('agendada'),
      c('rascunho'),
    ]);
    final r = await ServicoComandos(repo).resumoHoje();
    expect(r.qtdCorridasHoje, 2);
    expect(r.mensagem, contains('em 2 corridas'));
  });
}
