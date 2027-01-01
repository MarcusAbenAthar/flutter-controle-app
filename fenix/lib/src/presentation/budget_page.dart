import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/financial_repository.dart';
import '../domain/brazilian_quantity_parser.dart';
import '../domain/finance.dart';
import '../domain/money.dart';
import '../domain/money_parser.dart';
import '../domain/private_fare_calculator.dart';
import 'financial_providers.dart';
import 'formatters.dart';

class FenixBudgetPage extends ConsumerStatefulWidget {
  const FenixBudgetPage({super.key});

  @override
  ConsumerState<FenixBudgetPage> createState() => _FenixBudgetPageState();
}

class _FenixBudgetPageState extends ConsumerState<FenixBudgetPage> {
  final _formKey = GlobalKey<FormState>();
  final _distance = TextEditingController();
  final _duration = TextEditingController();
  final _outboundTolls = TextEditingController(text: '0');
  final _returnTolls = TextEditingController(text: '0');
  final _additional = TextEditingController(text: '0');

  static const _quantityParser = BrazilianQuantityParser();
  static const _moneyParser = BrazilianMoneyParser();
  static const _calculator = PrivateFareCalculator();

  bool _includeReturnTolls = false;
  PrivateFareQuote? _quote;

  @override
  void dispose() {
    _distance.dispose();
    _duration.dispose();
    _outboundTolls.dispose();
    _returnTolls.dispose();
    _additional.dispose();
    super.dispose();
  }

  void _invalidateQuote(String _) {
    if (_quote != null) setState(() => _quote = null);
  }

  String? _validateDistance(String? value) {
    final meters = _quantityParser.parseScaled(value ?? '', scale: 3);
    if (meters == null || meters <= 0 || meters > 2000000) {
      return 'Informe uma distância total válida (até 2.000 km).';
    }
    return null;
  }

  String? _validateDuration(String? value) {
    final minutes = _quantityParser.parseScaled(value ?? '', scale: 0);
    if (minutes == null || minutes < 0 || minutes > 1440) {
      return 'Informe um tempo total entre 0 e 1.440 minutos.';
    }
    return null;
  }

  String? _validateMoney(String? value) {
    final money = _moneyParser.parse(value ?? '');
    if (money == null || money.isNegative) {
      return 'Informe um valor válido e não negativo.';
    }
    return null;
  }

  Widget _field({
    required Key key,
    required String label,
    required TextEditingController controller,
    required String? Function(String?) validator,
    String? helperText,
    bool currency = false,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          currency ? RegExp(r'[0-9Rr\$., ]') : RegExp(r'[0-9., ]'),
        ),
      ],
      decoration: InputDecoration(labelText: label, helperText: helperText),
      validator: validator,
      onChanged: _invalidateQuote,
    );
  }

  void _calculate(DriverSettings settings) {
    if (!_formKey.currentState!.validate()) return;

    final distanceMeters = _quantityParser.parseScaled(
      _distance.text,
      scale: 3,
    );
    final durationMinutes = _quantityParser.parseScaled(
      _duration.text,
      scale: 0,
    );
    final outboundTolls = _moneyParser.parse(_outboundTolls.text);
    final returnTolls = _moneyParser.parse(_returnTolls.text);
    final additional = _moneyParser.parse(_additional.text);

    if (distanceMeters == null ||
        durationMinutes == null ||
        outboundTolls == null ||
        returnTolls == null ||
        additional == null) {
      return;
    }

    try {
      final quote = _calculator.calculate(
        settings: settings,
        distanceMeters: distanceMeters,
        durationSeconds: durationMinutes * 60,
        outboundTolls: outboundTolls,
        returnTolls: returnTolls,
        includeReturnTolls: _includeReturnTolls,
        additional: additional,
      );
      setState(() => _quote = quote);
    } on ArgumentError {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text('Confira os valores do orçamento.')),
        );
    }
  }

  Widget _quoteLine(String label, Money value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(formatMoney(value)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(financialRepositoryProvider);
    return StreamBuilder<SyncedValue<DriverSettings>?>(
      stream: repository.watchSettings(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Não foi possível carregar os custos do motorista.'),
          );
        }
        if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final synced = snapshot.data;
        if (synced == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Configure os custos do veículo na aba Conta antes de '
                'calcular um orçamento. Não serão usados valores presumidos.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final settings = synced.value;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Orçamento de corrida particular',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Informe a distância e o tempo totais da rota, considerando '
              'ida e volta. Pedágios são informados separadamente.',
            ),
            const SizedBox(height: 18),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  _field(
                    key: const ValueKey('budget-distance'),
                    label: 'Distância total (km)',
                    controller: _distance,
                    validator: _validateDistance,
                    helperText: 'Ida + volta. Ex.: 32,5',
                  ),
                  const SizedBox(height: 12),
                  _field(
                    key: const ValueKey('budget-duration'),
                    label: 'Tempo total (minutos)',
                    controller: _duration,
                    validator: _validateDuration,
                    helperText: 'Ida + volta. Ex.: 90',
                  ),
                  const SizedBox(height: 12),
                  _field(
                    key: const ValueKey('budget-outbound-tolls'),
                    label: 'Pedágios de ida (R\$)',
                    controller: _outboundTolls,
                    validator: _validateMoney,
                    currency: true,
                  ),
                  const SizedBox(height: 12),
                  _field(
                    key: const ValueKey('budget-return-tolls'),
                    label: 'Pedágios de volta (R\$)',
                    controller: _returnTolls,
                    validator: _validateMoney,
                    currency: true,
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _includeReturnTolls,
                    onChanged: (value) {
                      setState(() {
                        _includeReturnTolls = value ?? false;
                        _quote = null;
                      });
                    },
                    title: const Text('Incluir pedágios da volta'),
                  ),
                  const SizedBox(height: 12),
                  _field(
                    key: const ValueKey('budget-additional'),
                    label: 'Adicional (R\$)',
                    controller: _additional,
                    validator: _validateMoney,
                    currency: true,
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const ValueKey('calculate-budget'),
                      onPressed: () => _calculate(settings),
                      icon: const Icon(Icons.calculate_outlined),
                      label: const Text('Calcular orçamento'),
                    ),
                  ),
                ],
              ),
            ),
            if (_quote case final quote?) ...[
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Composição do orçamento',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 10),
                      _quoteLine(
                        'Custo do veículo e combustível',
                        quote.distanceCost,
                      ),
                      _quoteLine('Custo do tempo', quote.timeCost),
                      _quoteLine('Pedágios de ida', quote.outboundTolls),
                      _quoteLine('Pedágios de volta', quote.appliedReturnTolls),
                      _quoteLine('Adicional', quote.additional),
                      const Divider(height: 24),
                      _quoteLine('Preço calculado', quote.price),
                      _quoteLine('Preço por km', quote.pricePerKm),
                      const SizedBox(height: 8),
                      Text(
                        '${formatDistance(quote.distanceMeters)} • '
                        '${formatDuration(quote.durationSeconds)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (synced.hasPendingWrites || synced.isFromCache) ...[
              const SizedBox(height: 8),
              Text(
                synced.hasPendingWrites
                    ? 'Configurações aguardando sincronização.'
                    : 'Configurações carregadas do cache.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        );
      },
    );
  }
}
