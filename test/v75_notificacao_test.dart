import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

/// v75 frente A — notificação de corrida anotada (Marcus 28/12:
/// "apareceu a corrida de nove reais por dois quilômetros, ele
/// aceitou, pega os dados do aceite e joga na notificação").
/// Valor/km vêm do card; sem card, ausência declarada; uma
/// notificação por corrida; Dart com frescor e lote-resumo.
void main() {
  final base = DateTime(2026, 12, 28, 10);
  int ms(DateTime d) => d.millisecondsSinceEpoch;

  Corrida corrida({
    double valor = 9,
    String status = 'rascunho',
    DateTime? inicio,
    String id = 'auto-1',
  }) => Corrida(
    data: '2026-12-28',
    hora: '10:00',
    valor: valor,
    origem: '99',
    categoria: '99Pop',
    id: id,
    automatica: true,
    status: status,
    kmDestino: 2,
    inicioMs: ms(inicio ?? base),
    cycleId: 'ciclo-teste-1',
    captureId: 'captura-teste-1',
  );

  group('v75 texto do aviso', () {
    test('com valor do card: valor, km e R\$/km', () {
      final texto = textoCorridaAnotada(corrida());
      expect(texto, contains('R\$ 9,00'));
      expect(texto, contains('2,0 km'));
      expect(texto, contains('R\$ 4,50/km'));
    });

    test('sem valor: ausência do card, nunca promessa de fim', () {
      for (final status in ['rascunho', 'pendente-valor', 'fechada']) {
        final texto = textoCorridaAnotada(corrida(valor: 0, status: status));
        expect(texto, contains('valor do card não capturado — conferir'));
        expect(texto, isNot(contains('ao encerrar')));
        expect(texto, isNot(contains('R\$ 0,00')));
      }
    });
  });

  group('v75 decisão nativa (espelho puro)', () {
    test('card presente ≤10min: avisa no aceite', () {
      expect(
        decidirAvisoAnotada(
          fase: 'aceita',
          quandoMs: ms(base),
          aceiteMs: ms(base),
          snapshotAprovadoComIdentidade: true,
          snapshotCardQuandoMs: ms(base.subtract(const Duration(seconds: 20))),
        ),
        DecisaoAvisoAnotada.avisar,
      );
    });

    test('sem snapshot aprovado com identidade: não projeta '
        '(reauditoria item 12, supersede v75)', () {
      expect(
        decidirAvisoAnotada(fase: 'aceita', quandoMs: ms(base)),
        DecisaoAvisoAnotada.silenciosa,
      );
    });

    test('embarque tardio da mesma corrida não renotifica', () {
      expect(
        decidirAvisoAnotada(
          fase: 'embarque',
          quandoMs: ms(base.add(const Duration(minutes: 40))),
          aceiteAnteriorMs: ms(base),
        ),
        DecisaoAvisoAnotada.silenciosa,
      );
    });

    test('encadeada curta com card novo avisa sem encerrada', () {
      expect(
        decidirAvisoAnotada(
          fase: 'aceita',
          quandoMs: ms(base.add(const Duration(minutes: 12))),
          aceiteMs: ms(base.add(const Duration(minutes: 12))),
          snapshotAprovadoComIdentidade: true,
          snapshotCardQuandoMs: ms(base.add(const Duration(minutes: 11))),
          aceiteAnteriorMs: ms(base),
        ),
        DecisaoAvisoAnotada.avisar,
      );
    });

    test('encadeada sem snapshot aprovado: silenciosa (item 12)', () {
      expect(
        decidirAvisoAnotada(
          fase: 'aceita',
          quandoMs: ms(base.add(const Duration(minutes: 12))),
          aceiteAnteriorMs: ms(base),
        ),
        DecisaoAvisoAnotada.silenciosa,
      );
    });

    test(
      'após encerrada, aceite sem snapshot aprovado: silenciosa (item 12)',
      () {
        expect(
          decidirAvisoAnotada(
            fase: 'aceita',
            quandoMs: ms(base.add(const Duration(minutes: 12))),
            aceiteAnteriorMs: ms(base),
            faseAnteriorEncerrada: true,
          ),
          DecisaoAvisoAnotada.silenciosa,
        );
      },
    );

    test('encerrada e andamento são silenciosos', () {
      for (final fase in ['encerrada', 'andamento', 'espera', 'oferta']) {
        expect(
          decidirAvisoAnotada(fase: fase, quandoMs: ms(base)),
          DecisaoAvisoAnotada.silenciosa,
        );
      }
    });

    test('card velho (>10min) não casa; categoria incompatível idem', () {
      // Card velho não vira cardNovo: com corrida aberta, suprime.
      expect(
        decidirAvisoAnotada(
          fase: 'aceita',
          quandoMs: ms(base.add(const Duration(minutes: 30))),
          snapshotAprovadoComIdentidade: true,
          snapshotCardQuandoMs: ms(base.add(const Duration(minutes: 11))),
          aceiteAnteriorMs: ms(base),
        ),
        DecisaoAvisoAnotada.silenciosa,
      );
      expect(
        decidirAvisoAnotada(
          fase: 'aceita',
          quandoMs: ms(base.add(const Duration(minutes: 12))),
          snapshotAprovadoComIdentidade: true,
          snapshotCardQuandoMs: ms(base.add(const Duration(minutes: 11))),
          snapshotCategoriaCompativel: false,
          aceiteAnteriorMs: ms(base),
        ),
        DecisaoAvisoAnotada.silenciosa,
      );
    });
  });

  group('v75 Dart: frescor, correção e lote', () {
    test('corrida nova fresca avisa; velha ao abrir app não', () {
      expect(
        deveAvisarAnotada(
          antes: null,
          depois: corrida(),
          agora: base.add(const Duration(seconds: 30)),
        ),
        isTrue,
      );
      expect(
        deveAvisarAnotada(
          antes: null,
          depois: corrida(),
          agora: base.add(const Duration(hours: 3)),
        ),
        isFalse,
      );
    });

    test('correção 0→valor atualiza inclusive em rascunho', () {
      expect(
        deveAvisarAnotada(
          antes: corrida(valor: 0),
          depois: corrida(valor: 9),
          agora: base.add(const Duration(seconds: 45)),
        ),
        isTrue,
      );
    });

    test('fechamento e mudança de valor não renotificam', () {
      final agora = base.add(const Duration(minutes: 1));
      expect(
        deveAvisarAnotada(
          antes: corrida(),
          depois: corrida(status: 'fechada'),
          agora: agora,
        ),
        isFalse,
      );
      expect(
        deveAvisarAnotada(
          antes: corrida(),
          depois: corrida(valor: 11, status: 'fechada'),
          agora: agora,
        ),
        isFalse,
      );
    });

    test('lote vira um resumo; uma só mantém o texto dela', () {
      expect(textoResumoAvisos([corrida()]), textoCorridaAnotada(corrida()));
      final resumo = textoResumoAvisos([
        corrida(id: 'a'),
        corrida(id: 'b', valor: 11),
        corrida(id: 'c', valor: 0),
      ]);
      expect(resumo, contains('3 corridas anotadas'));
      expect(resumo, contains('R\$ 20,00'));
      expect(resumo, contains('1 sem valor do card — conferir'));
      expect(textoResumoAvisos(const []), '');
    });
  });
}
