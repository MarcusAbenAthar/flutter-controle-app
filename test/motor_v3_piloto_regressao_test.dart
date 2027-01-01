import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

Corrida corrida({
  String id = '',
  String captureId = 'cap-teste',
  String reajusteMotivo = '',
  double valor = 25,
  double kmDestino = 10,
  String status = 'fechada',
  bool reajusteAConfirmar = false,
  bool valorLidoDaTela = false,
  double valorFinalVisto = 0,
  int inicioMs = 100000,
  int fimMs = 700000,
  int atualizadaMs = 700000,
  int tempoEstimadoMin = 10,
}) => Corrida(
  data: '2027-01-01',
  hora: '10:00',
  valor: valor,
  origem: 'Uber',
  id: id,
  automatica: true,
  status: status,
  kmDestino: kmDestino,
  inicioMs: inicioMs,
  fimMs: fimMs,
  atualizadaMs: atualizadaMs,
  tempoEstimadoMin: tempoEstimadoMin,
  reajusteAConfirmar: reajusteAConfirmar,
  valorLidoDaTela: valorLidoDaTela,
  valorFinalVisto: valorFinalVisto,
  captureId: captureId,
  reajusteMotivo: reajusteMotivo,
);

void main() {
  group('Motor V3 — regressões Piloto', () {
    test('duplicata exata com mesmo instante e km não escapa', () {
      final existente = corrida(id: 'a');
      final candidata = corrida(id: 'b');

      expect(
        suspeitaDuplicidadeMesmoValor(
          candidata: candidata,
          existentes: [existente],
        ),
        isTrue,
      );
    });

    test('destravar não apaga marca sem valor final provado', () {
      final c = corrida(
        reajusteAConfirmar: true,
        valorLidoDaTela: true,
        valorFinalVisto: 0,
      );

      expect(destravarValidacaoCompativel([c]), isEmpty);
    });

    test('destravar exige valor final igual e km positivo', () {
      final c = corrida(
        reajusteAConfirmar: true,
        valorLidoDaTela: true,
        valorFinalVisto: 25,
      );
      final destravada = destravarValidacaoCompativel([c]);

      expect(destravada, hasLength(1));
      expect(destravada.single.reajusteAConfirmar, isFalse);
      expect(destravada.single.valorLidoDaTela, isFalse);
    });

    test('destravar mantém conferência quando km é zero', () {
      final c = corrida(
        kmDestino: 0,
        reajusteAConfirmar: true,
        valorLidoDaTela: true,
        valorFinalVisto: 25,
      );

      expect(destravarValidacaoCompativel([c]), isEmpty);
    });

    test('cronômetro não confirma valor com km zero', () {
      const inicio = 100000;
      final c = corrida(
        kmDestino: 0,
        status: 'rascunho',
        reajusteAConfirmar: false,
        valorLidoDaTela: true,
        valorFinalVisto: 0,
        inicioMs: inicio,
        fimMs: 0,
        atualizadaMs: inicio + 20 * 60000,
        tempoEstimadoMin: 10,
      );

      final (alteradas, _) = expirarRascunhosPresosDetalhado(
        [c],
        DateTime.fromMillisecondsSinceEpoch(inicio + 30 * 60000),
      );

      expect(alteradas, hasLength(1));
      expect(alteradas.single.status, 'fechada');
      expect(alteradas.single.kmDestino, 0);
      expect(alteradas.single.reajusteAConfirmar, isTrue);
      expect(alteradas.single.confirmado, isFalse);
    });

    test('mesmo captureId fora da janela de 30 min é duplicidade', () {
      final existente = corrida(id: 'a', captureId: 'cap-x');
      final candidata = corrida(
        id: 'b',
        captureId: 'cap-x',
        inicioMs: 100000 + 2 * 60 * 60000,
        fimMs: 100000 + 2 * 60 * 60000 + 600000,
        atualizadaMs: 100000 + 2 * 60 * 60000 + 600000,
      );
      expect(
        suspeitaDuplicidadeMesmoValor(
          candidata: candidata,
          existentes: [existente],
        ),
        isTrue,
      );
    });

    test('destravar recusa sem captureId e motivo duplicidade', () {
      expect(
        destravarValidacaoCompativel([
          corrida(
            captureId: '',
            reajusteAConfirmar: true,
            valorFinalVisto: 25,
          ),
        ]),
        isEmpty,
      );
      expect(
        destravarValidacaoCompativel([
          corrida(
            reajusteAConfirmar: true,
            reajusteMotivo: 'suspeita-duplicidade',
            valorFinalVisto: 25,
          ),
        ]),
        isEmpty,
      );
      expect(exigeConferirSemCaptureId(corrida(captureId: '')), isTrue);
      expect(exigeConferirSemCaptureId(corrida()), isFalse);
    });

    test('OCR tardio km0 não promove; com km promove', () {
      final pendente = corrida(status: 'pendente-valor', valor: 0);
      expect(
        ocrTardioPodePromoverConfirmada(
          atual: pendente,
          valorCompletado: 25,
          kmDestinoCompletado: 0,
          conflitoOcr: false,
          valorImplausivel: false,
        ),
        isFalse,
      );
      expect(
        ocrTardioPodePromoverConfirmada(
          atual: pendente,
          valorCompletado: 25,
          kmDestinoCompletado: 10,
          conflitoOcr: false,
          valorImplausivel: false,
        ),
        isTrue,
      );
      expect(confirmadaImutavelContraOcr(corrida()), isTrue);
    });

    test('cancelada Dart não é aceite e missão não contamina', () {
      expect(
        MotorV3Regras.ehTelaCancelada(['Reserva cancelada']),
        isTrue,
      );
      expect(
        missaoContaminaRegistro(
          linhas: ['Missão 7/7 viagens', 'Você ganhou R\$ 28'],
          destinoTexto: 'Centro',
        ),
        isTrue,
      );
      final leitura = interpretarTela('com.ubercab.driver', [
        'Corrida cancelada',
        'Taxa de cancelamento R\$ 5,00',
      ]);
      expect(leitura, isNotNull);
      expect(leitura!.cancelamento, isTrue);
      expect(leitura.valor, closeTo(5.00, 0.01));
    });

    test('voce ganhou em card real não vira candidato', () {
      final leitura = interpretarTela('com.ubercab.driver', [
        'Exclusivo',
        'Comfort',
        r'Você ganhou R$ 99,00',
        r'R$ 20,00',
        '3 min (0,7 km)',
        '6 min (2,4 km)',
        'Aceitar',
      ]);
      expect(leitura, isNotNull);
      expect(leitura!.fase, FaseCorrida.oferta);
      expect(leitura.valor, closeTo(20.00, 0.01));
      expect(leitura.valoresCandidatos, isNot(contains(99.00)));
    });

    test('tabela mostra etapas disparo/foto/ocr/pouso', () {
      final tabela = tabelaResumoCaptureIdV3(
        logMascarado:
            'captura capture=capA1234 pkg=Uber disparos=1 '
            'fotos=1 ocr=1 pouso=enfileirado-com-valor',
        corridasRecentes: [corrida(captureId: 'capA1234')],
      );
      expect(tabela, contains('disparo=1 foto=1 ocr=1'));
      expect(tabela, contains('pouso=enfileirado-com-valor'));
    });
  });
}
