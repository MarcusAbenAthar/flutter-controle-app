import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v50 (feedback do Marcus 25/12, notificação simplificada
/// aprovada): linha "Última:" ganha valor e km, mantendo
/// uma linha só sem truncar (≤48), uma ação e ●/○ como estão.
void main() {
  final agora = DateTime(2026, 12, 25, 9, 14);

  Corrida corrida({
    String data = '2026-12-24',
    String hora = '22:54',
    double valor = 18.5,
    String origem = 'Uber',
    String status = 'fechada',
    double kmIda = 0,
    double kmDestino = 8,
    bool valorLidoDaTela = false,
    bool reajusteAConfirmar = false,
  }) =>
      Corrida(
        data: data,
        hora: hora,
        valor: valor,
        origem: origem,
        automatica: true,
        status: status,
        kmIda: kmIda,
        kmDestino: kmDestino,
        valorLidoDaTela: valorLidoDaTela,
        reajusteAConfirmar: reajusteAConfirmar,
      );

  group('linha da última com valor e km (v50)', () {
    test('outro dia: data, hora, valor e km', () {
      final linha = linhaUltimaCorrida(corrida(), agora);
      expect(linha, 'Última: Uber 24/12 22:54 • R\$ 18,50 • 8,0 km');
      expect(linha.length, lessThanOrEqualTo(48));
    });

    test('hoje: só a hora, sem a data', () {
      final linha =
          linhaUltimaCorrida(corrida(data: '2026-12-25'), agora);
      expect(linha, 'Última: Uber 22:54 • R\$ 18,50 • 8,0 km');
      expect(linha.length, lessThanOrEqualTo(48));
    });

    test('km soma ida + destino, uma casa pt-BR', () {
      final linha =
          linhaUltimaCorrida(corrida(kmIda: 2.3, kmDestino: 5.7), agora);
      expect(linha, contains('8,0 km'));
    });

    test('pendente: valor a conferir, nunca inventado', () {
      final ontem = linhaUltimaCorrida(
          corrida(valor: 0, status: 'pendente-valor'), agora);
      // Pra caber em 48 a hora cai; data, frase e km ficam.
      expect(ontem, 'Última: Uber 24/12 • valor a conferir • 8,0 km');
      expect(ontem, isNot(contains('R\$')));
      expect(ontem.length, lessThanOrEqualTo(48));
      final hoje = linhaUltimaCorrida(
          corrida(
              data: '2026-12-25', valor: 0, status: 'pendente-valor'),
          agora);
      expect(hoje, 'Última: Uber 22:54 • valor a conferir • 8,0 km');
      expect(hoje.length, lessThanOrEqualTo(48));
    });

    test('lido da tela mantém a marca de conferir', () {
      final hoje = linhaUltimaCorrida(
          corrida(data: '2026-12-25', valorLidoDaTela: true), agora);
      expect(hoje, 'Última: Uber 22:54 • R\$ 18,50 conferir • 8,0 km');
      expect(hoje.length, lessThanOrEqualTo(48));
      final ontem =
          linhaUltimaCorrida(corrida(valorLidoDaTela: true), agora);
      expect(ontem, 'Última: Uber 24/12 • R\$ 18,50 conferir • 8,0 km');
      expect(ontem.length, lessThanOrEqualTo(48));
    });

    test('reajuste a confirmar também marca conferir', () {
      final linha =
          linhaUltimaCorrida(corrida(reajusteAConfirmar: true), agora);
      expect(linha, contains('R\$ 18,50 conferir'));
      expect(linha.length, lessThanOrEqualTo(48));
    });

    test('sem km não inventa 0,0 km', () {
      final linha = linhaUltimaCorrida(corrida(kmDestino: 0), agora);
      expect(linha, 'Última: Uber 24/12 22:54 • R\$ 18,50');
    });

    test('valor e km grandes continuam em uma linha ≤48', () {
      final linha = linhaUltimaCorrida(
          corrida(valor: 123.45, kmDestino: 123.4, valorLidoDaTela: true),
          agora);
      expect(linha, contains('R\$ 123,45'));
      expect(linha, contains('123,4 km'));
      expect(linha.length, lessThanOrEqualTo(48));
      final pendente = linhaUltimaCorrida(
          corrida(valor: 0, status: 'pendente-valor', kmDestino: 123.4),
          agora);
      expect(pendente, contains('valor a conferir'));
      expect(pendente, contains('123,4 km'));
      expect(pendente.length, lessThanOrEqualTo(48));
    });
  });

  group('resumo curto usa a linha nova (v50)', () {
    test('uma corrida hoje mostra a última com valor e km', () {
      final resumo = resumoLeitorCurto(
          [corrida(data: '2026-12-25', hora: '08:10')], agora);
      expect(resumo, 'Última: Uber 08:10 • R\$ 18,50 • 8,0 km');
    });

    test('várias hoje mantêm contagem e total confirmado', () {
      final resumo = resumoLeitorCurto([
        corrida(data: '2026-12-25', hora: '07:00', valor: 20),
        corrida(data: '2026-12-25', hora: '08:10', valor: 18.5),
      ], agora);
      expect(resumo, 'Hoje: 2 corridas • R\$ 38,50');
      expect(resumo.length, lessThanOrEqualTo(48));
    });

    test('nenhuma hoje mostra a última de ontem completa', () {
      expect(resumoLeitorCurto([corrida()], agora),
          'Última: Uber 24/12 22:54 • R\$ 18,50 • 8,0 km');
    });

    test('resumo longo da Conta também ganha km e conferir', () {
      final resumo = resumoLeitor([corrida(valorLidoDaTela: true)], agora);
      expect(resumo,
          contains('Última anotada: Uber R\$ 18,50 conferir • 8,0 km'));
      final pendente = resumoLeitor(
          [corrida(valor: 0, status: 'pendente-valor')], agora);
      expect(pendente, contains('valor a conferir • 8,0 km'));
      expect(pendente, isNot(contains('R\$ 0,00')));
    });
  });
}
