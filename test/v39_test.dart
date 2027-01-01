import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

// v39 — rua 24/12: turno na 99 sem anotar nenhuma corrida.
// Dump real (100 snapshots, 14h05–14h40): só overlay de
// navegação/gravação (km/h, "Gravando", "A gravação inicia
// perto do embarque"), diálogos e 99Abastece. A janela
// principal da corrida nunca era lida (só a ativa, que era
// o overlay do mesmo pacote). Correção nativa lê todas as
// janelas; aqui ficam as garantias do parser/processamento.
void main() {
  const pacote99 = 'com.app99.driver';
  const pacoteUber = 'com.ubercab.driver';
  final t0 = DateTime(2026, 12, 24, 12, 50);

  EventoLeitura ev(DateTime quando, String pacote, List<String> textos) =>
      EventoLeitura(quando: quando, pacote: pacote, textos: textos);

  group('sinais reais de 24/12', () {
    test('overlay fraco sozinho não cria corrida', () {
      final r = processarEventosLeitura(existentes: const [], eventos: [
        ev(t0, pacote99, ['32', 'km/h', 'Gravando']),
        ev(t0.add(const Duration(minutes: 3)), pacote99,
            ['A gravação inicia perto do embarque', 'km/h']),
        ev(t0.add(const Duration(minutes: 5)), pacote99,
            ['O passageiro pode gravar por segurança']),
      ]);
      expect(r, isEmpty);
    });

    test('99Abastece não anota, mesmo com R\$ e km', () {
      final tela = interpretarTela(pacote99, [
        '99Abastece',
        'Preço do combustível',
        'Etanol R\$ 3,70',
        'Melhor preço em 2,5km',
        'Valor a pagar(R\$) 50,00',
      ]);
      expect(tela, isNull);
    });

    test('janela principal com aceite cria; fim fecha com valor', () {
      final r = processarEventosLeitura(existentes: const [], eventos: [
        ev(t0, pacote99, ['Corrida aceita', '99Pop', '2,5 km', '8 min']),
        ev(t0.add(const Duration(minutes: 2)), pacote99,
            ['32', 'km/h', 'Gravando']),
        ev(t0.add(const Duration(minutes: 18)), pacote99,
            ['Corrida finalizada', 'Você ganhou', 'R\$ 18,40']),
      ]);
      expect(r, hasLength(1));
      expect(r.single.status, 'fechada');
      expect(r.single.valor, closeTo(18.40, 0.001));
      expect(r.single.inicioMs, t0.millisecondsSinceEpoch);
      expect(r.single.fimMs,
          t0.add(const Duration(minutes: 18)).millisecondsSinceEpoch);
    });

    test('oferta na janela principal continua sem registrar', () {
      final r = processarEventosLeitura(existentes: const [], eventos: [
        ev(t0, pacote99,
            ['Nova solicitação', 'R\$ 22,00', 'Aceitar', 'Recusar']),
      ]);
      expect(r, isEmpty);
    });
  });

  group('rascunho preso (Uber 12h50 sem fim)', () {
    Corrida presa() => Corrida(
          data: '2026-12-24',
          hora: '12:50',
          valor: 0,
          origem: 'Uber',
          id: 'auto-presa',
          automatica: true,
          status: 'rascunho',
          sessaoId: 's-presa',
          kmDestino: 2.5,
          inicioMs: t0.millisecondsSinceEpoch,
          atualizadaMs: t0.millisecondsSinceEpoch,
        );

    test('expira após 60 min sem sinal, editável e com fim', () {
      final r = expirarRascunhosPresos(
          [presa()], t0.add(const Duration(hours: 2)));
      expect(r, hasLength(1));
      expect(r.single.status, 'pendente-valor');
      expect(r.single.fimMs, t0.millisecondsSinceEpoch);
    });

    test('não expira corrida recente', () {
      final r = expirarRascunhosPresos(
          [presa()], t0.add(const Duration(minutes: 30)));
      expect(r, isEmpty);
    });

    test('aceite novo após silêncio nasce corrida nova', () {
      final r = processarEventosLeitura(existentes: [presa()], eventos: [
        ev(t0.add(const Duration(hours: 1)), pacoteUber,
            ['Aguardando usuário', 'Comfort', '1,2 km', '4 min']),
      ]);
      expect(r, hasLength(2));
      final antiga = r.firstWhere((c) => c.id == 'auto-presa');
      final nova = r.firstWhere((c) => c.id != 'auto-presa');
      expect(antiga.status, 'pendente-valor');
      expect(nova.status, 'rascunho');
      expect(nova.inicioMs,
          t0.add(const Duration(hours: 1)).millisecondsSinceEpoch);
    });
  });

  group('contadores de saúde', () {
    test('estado lê janelas/fases/sinal forte do mapa nativo', () {
      final e = estadoLeitorDeMapa({
        'servicoAtivo': true,
        'contJanelasApp': 120,
        'contJanelasOverlay': 340,
        'contFaseAceita': 3,
        'contFaseFraca': 90,
        'ultimoSinalForte': 'aceita (com.app99.driver)',
        'ultimoSinalForteMs': t0.millisecondsSinceEpoch,
      });
      expect(e.contJanelasApp, 120);
      expect(e.contJanelasOverlay, 340);
      expect(e.contFaseAceita, 3);
      final texto = textoContadores(e, t0);
      expect(texto, contains('Janelas lidas: principal 120'));
      expect(texto, contains('Último sinal forte: aceita'));
    });

    test('sem sinal forte, texto diz que aceite/fim não chega', () {
      final texto = textoContadores(const EstadoLeitor(), t0);
      expect(texto, contains('nenhum ainda'));
    });
  });
}
