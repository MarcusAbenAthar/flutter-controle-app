import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:controle/models/lancamento.dart';
import 'package:controle/services/repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('br.com.marcusaben.controle/storage');
  final storage = <String, String>{};
  var setManyCalls = 0;

  setUp(() {
    storage.clear();
    setManyCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      final args = Map<Object?, Object?>.from(call.arguments as Map);
      switch (call.method) {
        case 'get':
          return storage[args['key'] as String];
        case 'set':
          storage[args['key'] as String] = args['value'] as String;
          return null;
        case 'setMany':
          setManyCalls++;
          final values = Map<String, String>.from(args['values'] as Map);
          storage.addAll(values);
          return null;
        default:
          throw MissingPluginException();
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('restauração de snapshot local', () {
    test('não sobrescreve dados criados enquanto a nuvem era consultada', () async {
      final local = Lancamento(
        data: '2026-12-27',
        bruto: 75,
        km: 12,
      );
      storage['lancamentos_v1'] = jsonEncode([local.toJson()]);
      final repo = LocalRepository();

      final restaurou = await repo.restaurarSnapshotSeVazio(
        lancamentos: [
          Lancamento(data: '2026-12-27', bruto: 999, km: 99),
        ],
        corridas: const [],
        fechamentos: const [],
      );

      expect(restaurou, isFalse);
      expect(setManyCalls, 0);
      final persistido = jsonDecode(storage['lancamentos_v1']!) as List;
      expect((persistido.single as Map)['bruto'], 75);
    });

    test('configuração sozinha não bloqueia a restauração e a da nuvem vence', () async {
      // A-02: config local sem dono comprovado não é dado a
      // proteger nem migra para cima da conta; bloquear aqui era
      // o beco sem saída do legado só com config.
      storage['config_motorista_v1'] = jsonEncode(
        const ConfigMotorista(custoCarroSemana: 1200).toJson(),
      );
      final repo = LocalRepository();

      final restaurou = await repo.restaurarSnapshotSeVazio(
        lancamentos: [Lancamento(data: '2026-12-27', bruto: 120, km: 30)],
        corridas: const [],
        fechamentos: const [],
        config: const ConfigMotorista(custoCarroSemana: 900),
      );

      expect(restaurou, isTrue);
      expect(setManyCalls, 1);
      final config = jsonDecode(storage['config_motorista_v1']!) as Map;
      expect(config['custoCarroSemana'], 900);
    });

    test('sem config na nuvem, restauração preserva a config local', () async {
      storage['config_motorista_v1'] = jsonEncode(
        const ConfigMotorista(custoCarroSemana: 1200).toJson(),
      );
      final repo = LocalRepository();

      final restaurou = await repo.restaurarSnapshotSeVazio(
        lancamentos: [Lancamento(data: '2026-12-27', bruto: 120, km: 30)],
        corridas: const [],
        fechamentos: const [],
      );

      expect(restaurou, isTrue);
      final config = jsonDecode(storage['config_motorista_v1']!) as Map;
      expect(config['custoCarroSemana'], 1200);
    });

    test('configuração sozinha não conta como dado para migração', () async {
      storage['config_motorista_v1'] = jsonEncode(
        const ConfigMotorista(custoCarroSemana: 1200).toJson(),
      );
      final repo = LocalRepository();

      expect(await repo.temDadosParaMigracao(), isFalse);

      storage['lancamentos_v1'] = jsonEncode([
        Lancamento(data: '2026-12-27', bruto: 75, km: 12).toJson(),
      ]);
      expect(await repo.temDadosParaMigracao(), isTrue);
    });

    test('substitui listas em uma única chamada quando o local está vazio', () async {
      final repo = LocalRepository();
      final remoto = Lancamento(
        data: '2026-12-27',
        bruto: 120,
        km: 30,
      );

      final restaurou = await repo.restaurarSnapshotSeVazio(
        lancamentos: [remoto],
        corridas: const [],
        fechamentos: const [],
      );

      expect(restaurou, isTrue);
      expect(setManyCalls, 1);
      expect(jsonDecode(storage['lancamentos_v1']!).length, 1);
      expect(jsonDecode(storage['corridas_v1']!), isEmpty);
      expect(jsonDecode(storage['fechamentos_v1']!), isEmpty);
    });
  });
}
