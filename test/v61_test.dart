import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/tela_corridas.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/services/repository.dart';
import 'helpers/controle_repository_insert_if_absent_fake.dart';

class _RepoCorridas extends ControleRepository
    with ControleRepositoryInsertIfAbsentFake {
  List<Corrida> lista;
  Corrida? registrada;
  _RepoCorridas(this.lista);
  @override
  Future<List<Lancamento>> listarLancamentos() async => [];
  @override
  Future<void> salvarLancamento(Lancamento l) async {}
  @override
  Future<void> excluirLancamento(String data) async {}
  @override
  Future<ConfigMotorista> carregarConfig() async => const ConfigMotorista();
  @override
  Future<void> salvarConfig(ConfigMotorista c) async {}
  @override
  Future<List<Corrida>> listarCorridas(String data) async => lista;
  @override
  Future<List<Corrida>> listarTodasCorridas() async => lista;
  @override
  Future<void> adicionarCorrida(Corrida c) async {}
  @override
  Future<void> registrarCorridaAutomatica(Corrida c) async {
    registrada = c;
    lista = [for (final x in lista) x.id == c.id ? c : x];
  }

  @override
  Future<void> excluirCorrida(Corrida c) async {}
  @override
  Future<void> restaurarCorrida(Corrida c) async {}
  @override
  Future<void> restaurarFechamento(FechamentoDia f) async {}
  @override
  Future<FechamentoDia?> fecharDia(String data, double kmFinal) async => null;
  @override
  Future<List<FechamentoDia>> listarFechamentos() async => [];
  @override
  Future<void> limparTodosDados() async {}
}

/// v61 (dump 26/12 08:25, v60): card real Uber 07:53 em nó
/// único "R$ 37,08, 16.6 km Comfort" + "Aceitar" caiu sem-fase
/// (filtro anti-endereço casou ", 16"); "Encontro com [nome]"
/// não era embarque; UberX encerrada sem valor 08:23:37 e
/// "Última viagem de Uber X R$ 12,22" 08:23:56 não aplicou;
/// lista 99 com assinatura idêntica bloqueava OCR de aparição
/// nova; andamento forte lotava o depurador.
void main() {
  const uber = 'com.ubercab.driver';
  EventoLeitura ev(DateTime q, List<String> textos) =>
      EventoLeitura(quando: q, pacote: uber, textos: textos);
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 26, hh, mm, ss);

  group('filtro anti-endereço × linha monetária composta (v61)', () {
    test('nó real 07:53 vira oferta desconhecida 37,08 / 16,6 km', () {
      const no = 'R\$ 37,08, 16.6 km Comfort';
      // A máscara não come a linha composta.
      expect(mascararLinha(no), no);
      final l = interpretarTela(uber, [no, 'Aceitar']);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.tipoOferta, 'desconhecida');
      expect(l.valor, 37.08);
      expect(l.kmIda + l.kmDestino, closeTo(16.6, 0.001));
      expect(l.categoria, 'Comfort');
    });

    test('endereço composto é sanitizado, sinal fica', () {
      expect(
        mascararLinha('Rua das Flores, 123 • R\$ 20,00 • 5,0 km'),
        'R\$ 20,00 • 5,0 km',
      );
      expect(mascararLinha('R\$ 20,00 • Rua das Flores, 123'), 'R\$ 20,00');
      expect(mascararLinha('Embarque: Rua das Flores, 123, 2 min'), '2 min');
    });

    test('endereço sem sinal continua oculto', () {
      expect(mascararLinha('Rua das Flores, 123'), '[endereco oculto]');
      expect(
        mascararLinha('Avenida Paulista, 1000, Bela Vista, São Paulo'),
        '[endereco oculto]',
      );
      expect(mascararLinha('Maria Silva'), '[nome oculto]');
    });

    test('composta km/min sem valor também sobrevive', () {
      expect(mascararLinha('3 min, 1,2 km'), '3 min, 1,2 km');
      final l = interpretarTela(uber, [
        'Comfort',
        '3 min, 1,2 km',
        '18 min, 9,4 km',
        'Aceitar',
      ]);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.kmIda + l.kmDestino, closeTo(10.6, 0.001));
    });
  });

  group('Encontro com [nome] (v61)', () {
    test('nome mascarado na origem, nunca gravado', () {
      expect(mascararLinha('Encontro com Maria Silva'), 'Encontro com [nome]');
      expect(
        mascararLinha('Encontro com Maria Silva • 2 min'),
        'Encontro com [nome] • 2 min',
      );
    });

    test('vira embarque/aceita', () {
      final l = interpretarTela(uber, ['Encontro com [nome]']);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.aceita);
      expect(l.embarque, isTrue);
    });

    test('confirma card pendente sem criar duplicada', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(7, 53), ['R\$ 37,08, 16.6 km Comfort', 'Aceitar']),
          ev(h(7, 56), ['Encontro com [nome]']),
        ],
      );
      expect(r.tocadas.length, 1);
      expect(r.tocadas.single.valor, 37.08);
      expect(r.tocadas.single.kmTotal, closeTo(16.6, 0.001));
    });
  });

  group('valor final 19 s depois (v61)', () {
    test('sequência 08:23:37 → 08:23:56 fecha o mesmo registro', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(8, 5), ['Aguardando usuário', 'UberX']),
          ev(h(8, 23, 37), ['Viagem finalizada', 'UberX']),
          ev(h(8, 23, 56), ['Última viagem de Uber X R\$ 12,22']),
        ],
      );
      expect(r.tocadas.length, 1);
      final c = r.tocadas.single;
      expect(c.valor, 12.22);
      expect(c.status, 'fechada');
      expect(c.valorPendente, isFalse);
      // Motor V3 (feedback 17/18): sem km de viagem, valor cheio
      // vai para Conferir (fora do bruto) até completar o km.
      expect(c.reajusteAConfirmar, isTrue);
      expect(c.reajusteMotivo, 'km-viagem-ausente');
      expect(c.valorConfirmado, 0);
      // Desfecho no log mascarado.
      expect(
        r.avisos.any(
          (a) =>
              a.contains('encerrada-forte') &&
              a.contains('12,22') &&
              a.contains('aplicada no registro existente'),
        ),
        isTrue,
      );
    });

    test('encerrada sem valor deixa rastro de pendente', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(8, 5), ['Aguardando usuário', 'UberX']),
          ev(h(8, 23, 37), ['Viagem finalizada', 'UberX']),
        ],
      );
      expect(r.tocadas.single.status, 'pendente-valor');
      expect(
        r.avisos.any(
          (a) => a.contains('encerrada-forte') && a.contains('sem valor'),
        ),
        isTrue,
      );
    });
  });

  group('agendada (v61, Marcus 08:31)', () {
    test('card reserva vira candidato agendada com horário', () {
      final l = interpretarTela(uber, [
        'Solicitação de reserva',
        'Uber Reserve: Comfort',
        'Amanhã 6:40',
        '48 min (46,5 km)',
        'Fique online até 6:00',
        'Aceitar • R\$ 120,00',
      ], quando: h(20, 0));
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.tipoOferta, 'agendada');
      expect(l.agendada, isTrue);
      expect(l.valor, 120.00);
      final horario = DateTime.fromMillisecondsSinceEpoch(l.horarioAgendadoMs);
      expect(horario.day, 27);
      expect(horario.hour, 6);
      expect(horario.minute, 40);
    });

    test('aceite grava agendamento, ganho fora do bruto', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(20, 0), [
            'Solicitação de reserva',
            'Uber Reserve: Comfort',
            'Amanhã 6:40',
            '48 min (46,5 km)',
            'Aceitar • R\$ 120,00',
          ]),
          ev(h(20, 1), ['Reserva aceita', 'Amanhã 6:40']),
        ],
      );
      expect(r.tocadas.length, 1);
      final c = r.tocadas.single;
      expect(c.status, 'agendada');
      expect(c.data, '2026-12-27');
      expect(c.hora, '06:40');
      expect(c.valor, 120.00);
      expect(c.valorConfirmado, 0);
      expect(c.kmConfirmado, 0);
      expect(deveAvisarAnotada(antes: null, depois: c), isFalse);
    });

    test('só embarque no horário promove; final confirma ganho', () {
      final aceite = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(20, 0), [
            'Solicitação de reserva',
            'Amanhã 6:40',
            '48 min (46,5 km)',
            'Destino: Cambuí, Campinas - SP',
            'Aceitar • R\$ 120,00',
          ]),
          ev(h(20, 1), ['Reserva aceita', 'Amanhã 6:40']),
        ],
      );
      final agendada = aceite.tocadas.single;
      // Chegar a hora sem embarque não promove nem confirma.
      final vencida = expirarRascunhosPresos([
        agendada,
      ], DateTime(2026, 12, 27, 7, 0));
      expect(vencida, isEmpty);
      final r = processarEventosLeituraDetalhado(
        existentes: [agendada],
        eventos: [
          EventoLeitura(
            quando: DateTime(2026, 12, 27, 6, 42),
            pacote: uber,
            textos: ['Encontro com [nome]', 'Destino: Cambuí, Campinas - SP'],
          ),
          EventoLeitura(
            quando: DateTime(2026, 12, 27, 7, 35),
            pacote: uber,
            textos: ['Última viagem de Comfort R\$ 118,50'],
          ),
        ],
      );
      expect(r.tocadas.length, 1);
      final c = r.tocadas.single;
      expect(c.id, agendada.id);
      expect(c.data, '2026-12-27');
      expect(c.status, 'fechada');
      expect(c.valor, 118.50);
      expect(c.valorConfirmado, 118.50);
      expect(c.reajusteAConfirmar, isFalse);
    });

    test('cancelamento sem taxa não inventa valor', () {
      final aceite = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(20, 0), [
            'Solicitação de reserva',
            'Amanhã 6:40',
            'Aceitar • R\$ 120,00',
          ]),
          ev(h(20, 1), ['Reserva aceita', 'Amanhã 6:40']),
        ],
      );
      final r = processarEventosLeituraDetalhado(
        existentes: aceite.tocadas,
        eventos: [
          EventoLeitura(
            quando: DateTime(2026, 12, 27, 5, 0),
            pacote: uber,
            textos: ['Reserva cancelada'],
          ),
        ],
      );
      final c = r.tocadas.single;
      expect(c.status, 'cancelada');
      expect(c.valor, 0);
      expect(c.valorConfirmado, 0);
    });

    test('taxa de cancelamento inequívoca entra marcada', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          EventoLeitura(
            quando: DateTime(2026, 12, 27, 7, 0),
            pacote: uber,
            textos: [
              'Reserva cancelada',
              'Passageiro não apareceu',
              'Taxa de cancelamento R\$ 61,47',
            ],
          ),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, 61.47);
      expect(c.valorConfirmado, 61.47);
      expect(c.categoria, contains('cancelamento'));
    });

    test('várias agendadas coexistem', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(20, 0), [
            'Solicitação de reserva',
            'Amanhã 6:40',
            'Aceitar • R\$ 120,00',
          ]),
          ev(h(20, 1), ['Reserva aceita', 'Amanhã 6:40']),
          ev(h(20, 5), [
            'Solicitação de reserva',
            'Amanhã 14:35',
            'Aceitar • R\$ 55,09',
          ]),
          ev(h(20, 6), ['Reserva aceita', 'Amanhã 14:35']),
        ],
      );
      expect(r.tocadas.where((c) => c.agendada).length, 2);
    });
  });

  test('final maior que anunciado é reajuste a confirmar', () {
    final r = processarEventosLeituraDetalhado(
      existentes: const [],
      eventos: [
        ev(h(20, 0), [
          'Solicitação de reserva',
          'Amanhã 6:40',
          'Destino: Cambuí, Campinas - SP',
          'Aceitar • R\$ 120,00',
        ]),
        ev(h(20, 1), ['Reserva aceita', 'Amanhã 6:40']),
        EventoLeitura(
          quando: DateTime(2026, 12, 27, 6, 42),
          pacote: uber,
          textos: ['Encontro com [nome]', 'Destino: Cambuí, Campinas - SP'],
        ),
        EventoLeitura(
          quando: DateTime(2026, 12, 27, 7, 50),
          pacote: uber,
          textos: ['Última viagem de Comfort R\$ 132,00'],
        ),
      ],
    );
    final c = r.tocadas.single;
    expect(c.valor, 132.00);
    expect(c.reajusteAConfirmar, isTrue);
    expect(c.valorConfirmado, 0);
  });

  test('final igual ao anunciado confirma sem desconfiança', () {
    final r = processarEventosLeituraDetalhado(
      existentes: const [],
      eventos: [
        ev(h(9, 0), ['Comfort', 'R\$ 37,08, 16.6 km Comfort', 'Aceitar']),
        ev(h(9, 2), ['Encontro com [nome]']),
        ev(h(9, 40), ['Última viagem de Comfort R\$ 37,08']),
      ],
    );
    final c = r.tocadas.single;
    expect(c.valor, 37.08);
    expect(c.reajusteAConfirmar, isFalse);
    expect(c.valorConfirmado, 37.08);
  });

  testWidgets('área de corridas: lista uma a uma e ajusta valor', (
    tester,
  ) async {
    final repo = _RepoCorridas([
      const Corrida(
        id: 'a1',
        data: '2026-12-27',
        hora: '09:00',
        origem: 'Uber',
        valor: 40,
        kmDestino: 12,
        categoria: 'Comfort',
        automatica: true,
        status: 'agendada',
      ),
      const Corrida(
        id: 'f1',
        data: '2026-12-26',
        hora: '08:00',
        origem: '99',
        valor: 18.40,
        kmDestino: 7.3,
        tempoMin: 38,
        automatica: true,
        status: 'fechada',
        reajusteAConfirmar: true,
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TelaCorridas(repo: repo, hojeIso: '2026-12-27'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // v76: padrão diário; o cenário tem dois dias, amplia.
    await tester.tap(find.text('Tudo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Agendamentos (1)'), findsOneWidget);
    expect(find.textContaining('Conferir (1)'), findsOneWidget);
    await tester.ensureVisible(find.text('99 • R\$ 18,40'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('99 • R\$ 18,40'));
    await tester.pumpAndSettle();
    expect(find.text('Salvar e confirmar'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '24,90');
    await tester.tap(find.text('Salvar e confirmar'));
    await tester.pumpAndSettle();
    expect(repo.registrada?.valor, 24.90);
    expect(repo.registrada?.reajusteAConfirmar, isFalse);
    expect(repo.registrada?.status, 'fechada');
  });
}
