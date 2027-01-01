import 'package:controle/services/leitura_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

/// v27 — log real 23/12 19:58–20:35: serviço vivo, mas tudo
/// [sem-fase]/[ignorada]. "Corrida aceita" da 99 às 20:05:28
/// seguida de km/h contínuo não virou registro nenhum.
void main() {
  EventoLeitura ev(List<String> textos, DateTime quando,
          [String pacote = 'com.app99.driver']) =>
      EventoLeitura(quando: quando, pacote: pacote, textos: textos);
  DateTime t(int h, int m, [int s = 0]) => DateTime(2026, 12, 23, h, m, s);
  const uber = 'com.ubercab.driver';

  group('v27 log real da noite', () {
    test('99: "Corrida aceita" + km/h contínuo = 1 registro com início',
        () {
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(['1 corrida(s) nas opções de corridas', 'Definir meu destino'],
            t(19, 58)),
        ev(['Corrida aceita'], t(20, 5, 28)),
        ev(['32 km/h', 'A gravação inicia perto do embarque'], t(20, 7)),
        ev(['45 km/h', 'O passageiro pode gravar por segurança'], t(20, 12)),
        ev(['0 km/h'], t(20, 20)),
      ]);
      expect(tocadas, hasLength(1));
      final c = tocadas.single;
      expect(c.origem, '99');
      expect(c.inicioMs, t(20, 5, 28).millisecondsSinceEpoch);
      expect(c.rascunho, isTrue);
      // km/h é velocidade: nunca vira km da corrida.
      expect(c.kmTotal, 0);
      expect(textoCorridaAnotada(c),
          contains('valor do card não capturado — conferir'));
    });

    test('km/h e gravação sozinhos, sem fase forte, não criam nada', () {
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(['38 km/h'], t(20, 7)),
        ev(['A gravação inicia perto do embarque'], t(20, 8)),
        ev(['O passageiro pode gravar por segurança'], t(20, 9)),
      ]);
      expect(tocadas, isEmpty);
      final l = interpretarTela('com.app99.driver', ['38 km/h']);
      expect(l, isNotNull);
      expect(l!.fraca, isTrue);
      expect(l.kmDestino, 0);
    });

    test('espera/online da 99 nunca anota', () {
      for (final tela in [
        ['1 corrida(s) nas opções de corridas'],
        ['Definir meu destino'],
        ['2 corrida(s) nas opções de corridas', 'Definir meu destino'],
      ]) {
        expect(interpretarTela('com.app99.driver', tela), isNull);
      }
    });

    test('promoção e dinâmico da Uber: zero registro, valor fora', () {
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(['Conclua 8 viagens e ganhe R\$ 40 a mais'], t(19, 59), uber),
        ev(['Pico de ganhos em VCP'], t(20, 0), uber),
        ev(['Preço dinâmico no Campinas!'], t(20, 1), uber),
      ]);
      expect(tocadas, isEmpty);
      // Banner de promoção junto de tela real não rouba o valor.
      final l = interpretarTela(uber, [
        'Destino de [nome]',
        'UberX',
        '5,3 km',
        '12 min',
        'Conclua 8 viagens e ganhe R\$ 40 a mais',
      ]);
      expect(l, isNotNull);
      expect(l!.valor, 0);
    });

    test('"ÚLTIMA VIAGEM" com valor fecha pendente, sem duplicar', () {
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(['Entrega ⸱ Comfort', 'Solicitações pausadas', '1,2 km', '3 min'],
            t(19, 40), uber),
        ev(['Como foi a viagem?', 'Entrega ⸱ Comfort'], t(20, 2), uber),
        // Tela de ganhos bem depois do fim: valor da última
        // viagem fecha o pendente; total do dia fica fora.
        ev([
          'ÚLTIMA VIAGEM',
          'R\$ 28,75',
          '13 viagens concluídas',
          'Ganhos de hoje R\$ 412,00',
        ], t(20, 35), uber),
      ]);
      expect(tocadas, hasLength(1));
      final c = tocadas.single;
      expect(c.valor, 28.75);
      expect(c.status, 'fechada');
      expect(c.fimMs, t(20, 2).millisecondsSinceEpoch);
    });

    test('compartilhar log: resultado nativo nunca é silêncio', () {
      final ok = resultadoCompartilharDeMapa(
          {'ok': true, 'caminho': 'Downloads/depurador_tela-x.zip', 'bytes': 204800});
      expect(ok.ok, isTrue);
      expect(ok.detalhe, contains('Downloads/depurador_tela-x.zip'));
      expect(ok.detalhe, contains('200 KB'));
      final erro = resultadoCompartilharDeMapa(
          {'ok': false, 'erro': 'IllegalStateException: nenhuma tela'});
      expect(erro.ok, isFalse);
      expect(erro.detalhe, contains('nenhuma tela'));
      expect(resultadoCompartilharDeMapa(null).ok, isFalse);
    });

    test('Uber+99 simultâneos: fraca da 99 não mexe na Uber', () {
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(['Corrida aceita'], t(20, 5, 28)),
        ev(['Pico de ganhos em VCP'], t(20, 6), uber),
        ev(['40 km/h'], t(20, 10)),
        ev(['Conclua 8 viagens e ganhe R\$ 40 a mais'], t(20, 11), uber),
      ]);
      expect(tocadas, hasLength(1));
      expect(tocadas.single.origem, '99');
    });
  });
}
