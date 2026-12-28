import 'package:controle/services/leitura_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

/// v28 — dump real 23/12 20:09–21:07 (100 telas, tudo
/// [sem-fase]/[ignorada] na v26): navegação da 99 (navicard +
/// "Ir" + km/h), espera/menu da 99 e tendências/promoção da
/// Uber. Fixtures sintéticas com os mesmos rótulos, sem dados
/// reais. Lacunas: retorno à espera não fechava o fim e a
/// máscara do log resumido deixava passar endereço da 99.
void main() {
  EventoLeitura ev(List<String> textos, DateTime quando,
          [String pacote = 'com.app99.driver']) =>
      EventoLeitura(quando: quando, pacote: pacote, textos: textos);
  DateTime t(int h, int m, [int s = 0]) => DateTime(2026, 12, 23, h, m, s);
  const espera99 = [
    'Preferências de solicitações',
    'Ferramentas de aceitação',
    'Definir meu destino',
    'Preferências de serviços',
    'Status da solicitação',
    'Desconectar',
  ];

  group('v28 dump real anonimizado', () {
    test('99 ponta a ponta: aceita, navegação km/h, espera fecha fim',
        () {
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(['Corrida aceita'], t(20, 5, 28)),
        ev(['Ir', '32 km/h'], t(20, 9)),
        ev(['Ir', '0 km/h'], t(20, 40)),
        ev(espera99, t(21, 7, 58)),
      ]);
      expect(tocadas, hasLength(1));
      final c = tocadas.single;
      expect(c.inicioMs, t(20, 5, 28).millisecondsSinceEpoch);
      expect(c.fimMs, t(21, 7, 58).millisecondsSinceEpoch);
      expect(c.valorPendente, isTrue);
      expect(c.kmTotal, 0);
    });

    test('espera sozinha, sem corrida aberta, não cria nada', () {
      expect(
          processarEventosLeitura(
              existentes: const [], eventos: [ev(espera99, t(21, 7))]),
          isEmpty);
    });

    test('menu logo após aceitar (<2 min) não encerra', () {
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(['Corrida aceita'], t(20, 5)),
        ev(espera99, t(20, 6)),
      ]);
      expect(tocadas.single.fimMs, 0);
      expect(tocadas.single.rascunho, isTrue);
    });

    test('espera da 99 não fecha corrida aberta da Uber', () {
      final tocadas = processarEventosLeitura(existentes: const [], eventos: [
        ev(['Solicitações pausadas', 'Entrega ⸱ Comfort', '8 km', '19 min'],
            t(20, 5), 'com.ubercab.driver'),
        ev(espera99, t(20, 40)),
      ]);
      expect(tocadas, hasLength(1));
      expect(tocadas.single.origem, 'Uber');
      expect(tocadas.single.fimMs, 0);
    });

    test('máscara cobre endereço da 99 em todos os formatos', () {
      for (final linha in [
        'R. Exemplo, Bairro Teste, Cidade Teste',
        'Rod. Exemplo, km 10, Cidade Teste',
        'Saída: Rua Exemplo, 123, Bairro Teste',
        'Rua Exemplo, Bairro Teste, Cidade Teste',
        'Exemplo Sem Prefixo, Bairro Teste, Cidade Teste',
        'Embarque: Exemplo, Bairro Teste',
      ]) {
        expect(mascararLinha(linha), '[endereco oculto]', reason: linha);
      }
      // Bairro/cidade/UF validado continua visível (é o registro).
      expect(mascararLinha('Centro, Campinas - SP'), 'Centro, Campinas - SP');
      expect(mascararLinha('Corrida aceita'), 'Corrida aceita');
      expect(mascararLinha('32 km/h'), '32 km/h');
    });
  });
}
