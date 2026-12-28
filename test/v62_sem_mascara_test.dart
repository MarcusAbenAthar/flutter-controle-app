import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/leitura_corrida.dart';

/// v62 (Marcus 26/12 09:22): sem máscara no processo,
/// descarta o sensível depois. Leitura enxerga a tela
/// inteira bruta; nome/endereço nunca persistem em
/// registro, avisos/log ou JSON (banco/nuvem).
void main() {
  const uber = 'com.ubercab.driver';
  DateTime h(int hh, int mm) => DateTime(2026, 12, 26, hh, mm);
  EventoLeitura ev(DateTime q, List<String> t) =>
      EventoLeitura(quando: q, pacote: uber, textos: t);

  const nome = 'Maria Silva';
  const rua = 'Rua das Flores, 123';

  test('linha composta bruta não é descartada na leitura', () {
    final l = interpretarTela(uber, [
      'Comfort',
      'Exclusivo',
      'R\$ 38,50',
      '6 min (2.5 km) $rua - Centro, Campinas - SP',
      '14 minutos (6.5 km) Avenida Paulista, 9876 - Bela Vista, '
          'São Paulo - SP',
      'Aceitar',
    ]);
    expect(l, isNotNull);
    expect(l!.fase, FaseCorrida.oferta);
    expect(l.valor, 38.50);
    expect(l.kmIda, closeTo(2.5, 0.001));
    expect(l.kmDestino, closeTo(6.5, 0.001));
    // Só bairro/cidade/UF extraídos.
    expect(l.bairroDestino, 'Bela Vista');
    expect(l.cidadeDestino, 'São Paulo');
    expect(l.ufDestino, 'SP');
  });

  test('Encontro com nome bruto é embarque, nome não persiste', () {
    final l = interpretarTela(uber, ['Encontro com $nome']);
    expect(l!.fase, FaseCorrida.aceita);
    expect(l.embarque, isTrue);
  });

  test('nome/endereço fora de registro, avisos e JSON', () {
    final r = processarEventosLeituraDetalhado(
      existentes: const [],
      eventos: [
        ev(h(9, 0), [
          'Comfort',
          'Exclusivo',
          'R\$ 38,50',
          '6 min (2.5 km) $rua - Centro, Campinas - SP',
          '14 minutos (6.5 km) Avenida Paulista, 9876 - '
              'Bela Vista, São Paulo - SP',
          'Aceitar',
        ]),
        ev(h(9, 6), ['Encontro com $nome']),
        ev(h(9, 25), ['Última viagem de Comfort R\$ 38,50']),
      ],
    );
    expect(r.tocadas.length, 1);
    final c = r.tocadas.single;
    expect(c.valor, 38.50);
    final artefatos = [
      jsonEncode(c.toJson()),
      r.avisos.join('\n'),
      c.bairroEmbarque,
      c.bairroDestino,
      c.cidadeDestino,
    ].join('\n');
    expect(artefatos.contains(nome), isFalse);
    expect(artefatos.contains('Maria'), isFalse);
    expect(artefatos.contains('Rua das Flores'), isFalse);
    expect(artefatos.contains('Avenida Paulista'), isFalse);
    expect(artefatos.contains("9876"), isFalse);
    // Bairro/cidade/UF úteis ficam.
    expect(c.bairroDestino, 'Bela Vista');
    expect(c.cidadeDestino, 'São Paulo');
  });

  test('arquitetura: valor+tempo/km sem botão é candidato, '
      'aceite extrai', () {
    final card = [
      'R\$ 42,00',
      '4 min (1.8 km)',
      '16 minutos (9.2 km)',
    ];
    final l = interpretarTela(uber, card);
    expect(l!.fase, FaseCorrida.oferta);
    expect(l.valor, 42.00);
    final soCard = processarEventosLeituraDetalhado(
      existentes: const [],
      eventos: [ev(h(10, 0), card)],
    );
    expect(soCard.tocadas, isEmpty);
    final r = processarEventosLeituraDetalhado(
      existentes: const [],
      eventos: [
        ev(h(10, 0), card),
        ev(h(10, 1), ['Aguardando usuário', 'Comfort']),
      ],
    );
    expect(r.tocadas.single.valor, 42.00);
    expect(r.tocadas.single.kmTotal, closeTo(11.0, 0.001));
  });

  test('nota casa candidato x aceite e descarta depois', () {
    List<String> card(String valor, String nota) => [
          'Comfort',
          'R\$ $valor',
          '★ $nota (652)',
          'Verificado',
          '6 min (2.5 km)',
          '14 minutos (6.5 km)',
          'Aceitar',
        ];
    final r = processarEventosLeituraDetalhado(
      existentes: const [],
      eventos: [
        ev(h(11, 0), card('30,00', '4,80')),
        ev(h(11, 1), card('38,50', '4,93')),
        ev(h(11, 2), ['Aguardando usuário', 'Comfort', '★ 4,93 (652)']),
      ],
    );
    expect(r.tocadas.single.valor, 38.50);
    // Nota nao persiste: fora de JSON, avisos e pendentes.
    final artefatos = [
      jsonEncode(r.tocadas.single.toJson()),
      r.avisos.join('\n'),
      jsonEncode({
        for (final e in r.cardsPendentes.entries) e.key: e.value.toJson(),
      }),
    ].join('\n');
    expect(artefatos.contains('4,93'), isFalse);
    expect(artefatos.contains('652'), isFalse);
    expect(r.cardsPendentes.values.where((c) => !c.agendada), isEmpty);
  });

  test('máscara continua valendo na saída', () {
    expect(mascararLinha(rua), '[endereco oculto]');
    expect(mascararLinha(nome), '[nome oculto]');
    expect(mascararLinha('Encontro com $nome'), 'Encontro com [nome]');
  });
}
