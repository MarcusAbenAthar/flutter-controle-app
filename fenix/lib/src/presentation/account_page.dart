import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/financial_repository.dart';
import '../domain/brazilian_quantity_parser.dart';
import '../domain/finance.dart';
import '../domain/money.dart';
import '../domain/money_parser.dart';
import 'financial_providers.dart';

class FenixAccountPage extends ConsumerStatefulWidget {
  const FenixAccountPage({super.key});

  @override
  ConsumerState<FenixAccountPage> createState() => _FenixAccountPageState();
}

class _FenixAccountPageState extends ConsumerState<FenixAccountPage> {
  final _formKey = GlobalKey<FormState>();
  final _weeklyVehicleCost = TextEditingController();
  final _weeklyDistanceKm = TextEditingController();
  final _fuelPrice = TextEditingController();
  final _consumption = TextEditingController();
  final _valuePerMinute = TextEditingController();
  final _dailyNetTarget = TextEditingController();

  static const _moneyParser = BrazilianMoneyParser();
  static const _quantityParser = BrazilianQuantityParser();

  int _paymentWeekday = DateTime.monday;
  bool _loaded = false;
  bool _saving = false;
  bool _saved = false;

  @override
  void dispose() {
    _weeklyVehicleCost.dispose();
    _weeklyDistanceKm.dispose();
    _fuelPrice.dispose();
    _consumption.dispose();
    _valuePerMinute.dispose();
    _dailyNetTarget.dispose();
    super.dispose();
  }

  void _populate(DriverSettings settings) {
    _weeklyVehicleCost.text = _formatMoney(settings.vehicleCostPerWeek);
    _weeklyDistanceKm.text = _formatScaled(
      settings.distanceBudgetPerWeekMeters,
      scale: 3,
    );
    _fuelPrice.text = _formatMoney(settings.fuelPricePerLitre);
    _consumption.text = _formatScaled(
      settings.consumptionMilliKmPerLitre,
      scale: 3,
    );
    _valuePerMinute.text = _formatMoney(settings.valuePerMinute);
    _dailyNetTarget.text = _formatMoney(settings.dailyNetTarget);
    _paymentWeekday = settings.vehiclePaymentWeekday;
  }

  String _formatMoney(Money money) {
    final absolute = money.cents.abs();
    final whole = absolute ~/ 100;
    final cents = (absolute % 100).toString().padLeft(2, '0');
    final digits = whole.toString();
    final groups = <String>[];
    for (var end = digits.length; end > 0; end -= 3) {
      final start = end - 3 < 0 ? 0 : end - 3;
      groups.insert(0, digits.substring(start, end));
    }
    return '${money.isNegative ? '-' : ''}R\$ ${groups.join('.')},$cents';
  }

  String _formatScaled(int value, {required int scale}) {
    var factor = 1;
    for (var index = 0; index < scale; index++) {
      factor *= 10;
    }
    final whole = value ~/ factor;
    final fraction = (value % factor).toString().padLeft(scale, '0');
    return '$whole,$fraction';
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  Future<void> _save(FinancialRepository repository) async {
    if (!_formKey.currentState!.validate()) return;

    final vehicleCost = _moneyParser.parse(_weeklyVehicleCost.text);
    final weeklyDistance = _quantityParser.parseScaled(
      _weeklyDistanceKm.text,
      scale: 3,
    );
    final fuelPrice = _moneyParser.parse(_fuelPrice.text);
    final consumption = _quantityParser.parseScaled(
      _consumption.text,
      scale: 3,
    );
    final valuePerMinute = _moneyParser.parse(_valuePerMinute.text);
    final dailyTarget = _moneyParser.parse(_dailyNetTarget.text);

    if (vehicleCost == null ||
        weeklyDistance == null ||
        fuelPrice == null ||
        consumption == null ||
        valuePerMinute == null ||
        dailyTarget == null) {
      _showMessage('Confira os valores informados.', error: true);
      return;
    }

    final settings = DriverSettings(
      vehicleCostPerWeek: vehicleCost,
      distanceBudgetPerWeekMeters: weeklyDistance,
      fuelPricePerLitre: fuelPrice,
      valuePerMinute: valuePerMinute,
      consumptionMilliKmPerLitre: consumption,
      dailyNetTarget: dailyTarget,
      vehiclePaymentWeekday: _paymentWeekday,
    );

    try {
      settings.validate();
      setState(() => _saving = true);
      await repository.putSettings(settings);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
      _showMessage('Custos e meta salvos no Firebase.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage('Não foi possível salvar: $error', error: true);
    }
  }

  String? _validateMoney(String? value) {
    final parsed = _moneyParser.parse(value ?? '');
    return parsed == null || parsed.isNegative
        ? 'Informe um valor válido e não negativo.'
        : null;
  }

  String? _validateQuantity(
    String? value, {
    required int scale,
    required bool mustBePositive,
  }) {
    final parsed = _quantityParser.parseScaled(value ?? '', scale: scale);
    if (parsed == null || (mustBePositive && parsed <= 0)) {
      return 'Informe um número válido.';
    }
    return null;
  }

  Widget _moneyField({
    required Key key,
    required String label,
    required TextEditingController controller,
    String? helperText,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9Rr\$., ]')),
      ],
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
      ),
      validator: _validateMoney,
    );
  }

  Widget _quantityField({
    required Key key,
    required String label,
    required TextEditingController controller,
    required int scale,
    required bool mustBePositive,
    String? helperText,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9., ]')),
      ],
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
      ),
      validator: (value) => _validateQuantity(
        value,
        scale: scale,
        mustBePositive: mustBePositive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(financialRepositoryProvider);
    return StreamBuilder<SyncedValue<DriverSettings>?>(
      stream: repository.watchSettings(),
      builder: (context, snapshot) {
        if (!_loaded && snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Não foi possível carregar as configurações: ${snapshot.error}'),
            ),
          );
        }
        if (!_loaded) {
          final synced = snapshot.data;
          if (synced != null) _populate(synced.value);
          _loaded = true;
        }

        final synced = snapshot.data;
        return Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Custos do motorista',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Esses valores alimentam o orçamento de corridas particulares '
                'e os indicadores financeiros. Não são valores de exemplo.',
              ),
              if (synced != null) ...[
                const SizedBox(height: 8),
                Text(
                  synced.hasPendingWrites
                      ? 'Há alterações aguardando sincronização.'
                      : synced.isFromCache
                      ? 'Configuração carregada do cache do Firebase.'
                      : 'Configuração sincronizada com o Firebase.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
              _moneyField(
                key: const ValueKey('settings-weekly-vehicle-cost'),
                label: 'Custo do carro por semana (R\$)',
                controller: _weeklyVehicleCost,
              ),
              _quantityField(
                key: const ValueKey('settings-weekly-distance'),
                label: 'Distância prevista por semana (km)',
                controller: _weeklyDistanceKm,
                scale: 3,
                mustBePositive: true,
              ),
              _moneyField(
                key: const ValueKey('settings-fuel-price'),
                label: 'Preço do combustível por litro (R\$)',
                controller: _fuelPrice,
              ),
              _quantityField(
                key: const ValueKey('settings-consumption'),
                label: 'Consumo do veículo (km/L)',
                controller: _consumption,
                scale: 3,
                mustBePositive: true,
              ),
              _moneyField(
                key: const ValueKey('settings-value-per-minute'),
                label: 'Valor desejado por minuto (R\$)',
                controller: _valuePerMinute,
                helperText: 'Usado no orçamento particular.',
              ),
              _moneyField(
                key: const ValueKey('settings-daily-target'),
                label: 'Meta líquida diária (R\$)',
                controller: _dailyNetTarget,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: _paymentWeekday,
                decoration: const InputDecoration(
                  labelText: 'Dia do pagamento semanal do carro',
                ),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('Segunda-feira')),
                  DropdownMenuItem(value: 2, child: Text('Terça-feira')),
                  DropdownMenuItem(value: 3, child: Text('Quarta-feira')),
                  DropdownMenuItem(value: 4, child: Text('Quinta-feira')),
                  DropdownMenuItem(value: 5, child: Text('Sexta-feira')),
                  DropdownMenuItem(value: 6, child: Text('Sábado')),
                  DropdownMenuItem(value: 7, child: Text('Domingo')),
                ],
                onChanged: _saving
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _paymentWeekday = value);
                        }
                      },
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                key: const ValueKey('settings-save'),
                onPressed: _saving ? null : () => _save(repository),
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_saving ? 'Salvando...' : 'Salvar configurações'),
              ),
              if (_saved)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Configurações salvas.'),
                ),
            ],
          ),
        );
      },
    );
  }
}
