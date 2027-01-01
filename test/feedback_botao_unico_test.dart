import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// Marcus 30/12 13:43: "Tem que ir tudo num botão só".
/// Enviar feedback manda diagnóstico + depurador ligado +
/// imagem OCR recente para a caixa central (limite de texto
/// 200.000 da RLS; pacote mira 195.000). Corte declarado,
/// imagem nunca cortada no meio.
void main() {
  _auditoria();
  test('tudo junto: base + depurador + imagem', () {
    final p = montarPacoteFeedbackCompleto(
      pacoteBase: 'DIAGNOSTICO',
      depuradorLigado: true,
      logDepurador: 'DUMP DA TELA',
      imagemBase64: 'QUJD',
    );
    expect(p, contains('DIAGNOSTICO'));
    expect(p, contains('DUMP DA TELA'));
    expect(p, contains('QUJD'));
    expect(p.length, lessThanOrEqualTo(limitePacoteFeedbackCentral));
  });

  test('depurador desligado declara, não inventa dump', () {
    final p = montarPacoteFeedbackCompleto(
      pacoteBase: 'DIAGNOSTICO',
      depuradorLigado: false,
      logDepurador: 'NAO DEVE IR',
    );
    expect(p, contains('Depurador desligado'));
    expect(p, isNot(contains('NAO DEVE IR')));
    expect(p, contains('Nenhuma imagem recente'));
  });

  test('depurador gigante trunca pela cauda e declara', () {
    final log = '${'A' * 5000}FIM-RECENTE';
    final p = montarPacoteFeedbackCompleto(
      pacoteBase: 'BASE',
      depuradorLigado: true,
      logDepurador: log,
      limite: 2000,
    );
    expect(p.length, lessThanOrEqualTo(2000));
    expect(p, contains('truncado pela cauda'));
    expect(p, contains('FIM-RECENTE'));
  });

  test('imagem que não cabe é declarada fora, nunca cortada', () {
    final p = montarPacoteFeedbackCompleto(
      pacoteBase: 'B' * 1500,
      depuradorLigado: false,
      logDepurador: '',
      imagemBase64: 'C' * 1000,
      limite: 2000,
    );
    // Auditoria: base trunca declarado para a imagem caber
    // inteira; imagem nunca é cortada no meio.
    expect(p, contains('Diagnóstico truncado'));
    expect(p, contains('C' * 1000));
    expect(p.length, lessThanOrEqualTo(2000));
  });

  // Marcus 30/12 12:06: reajuste sem excesso provado volta a
  // ficar fora do bruto, mesmo com seção forte km+tempo.
  test('final maior sem excesso: reajuste a confirmar', () {
    const uber = 'com.ubercab.driver';
    DateTime h(int hh, int mm) => DateTime(2026, 12, 30, hh, mm);
    final existente = Corrida(
      data: '2026-12-30',
      hora: '10:00',
      valor: 23.00,
      origem: 'Uber',
      categoria: 'Comfort',
      id: 'auto-x',
      automatica: true,
      status: 'fechada',
      inicioMs: h(10, 0).millisecondsSinceEpoch,
      fimMs: h(10, 20).millisecondsSinceEpoch,
      atualizadaMs: h(10, 20).millisecondsSinceEpoch,
      valorDoCard: true,
      kmDestino: 12.0,
      tempoEstimadoMin: 15,
    );
    final r = processarEventosLeituraDetalhado(
      existentes: [existente],
      eventos: [
        EventoLeitura(
          quando: h(10, 25),
          pacote: uber,
          textos: [
            'Última viagem de Comfort',
            'R\$ 33,03',
            '15min00s',
            '12,0 km',
          ],
        ),
      ],
    );
    expect(r.tocadas.single.valor, 23.00);
    expect(r.tocadas.single.reajusteAConfirmar, isTrue);
  });
}

void _auditoria() {
  test('auditoria: base gigante trunca declarado, imagem inteira', () {
    final p = montarPacoteFeedbackCompleto(
      pacoteBase: 'B' * 5000,
      depuradorLigado: false,
      logDepurador: '',
      imagemBase64: 'QUJD' * 50,
      limite: 2000,
    );
    expect(p.length, lessThanOrEqualTo(2000));
    expect(p, contains('Diagnóstico truncado'));
    expect(p, contains('QUJD' * 50));
  });
}
