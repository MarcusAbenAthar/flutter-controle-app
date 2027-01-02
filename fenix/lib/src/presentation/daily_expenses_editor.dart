import 'package:material_ui/material_ui.dart';

import '../application/financial_repository.dart';
import '../domain/daily_entry.dart';
import '../domain/money.dart';
import '../domain/money_parser.dart';
import 'formatters.dart';

class DailyExpensesEditor extends StatefulWidget {
  const DailyExpensesEditor({
    required this.date,
    required this.repository,
    required this.entry,
    this.readOnly = false,
    super.key,
  });

  final String date;
  final FinancialRepository repository;
  final DailyEntry? entry;
  final bool readOnly;

  @override
  State<DailyExpensesEditor> createState() => _DailyExpensesEditorState();
}

class _DailyExpensesEditorState extends State<DailyExpensesEditor> {
  final _fuel = TextEditingController();
  final _food = TextEditingController();
  final _other = TextEditingController();
  final _moneyParser = const BrazilianMoneyParser();
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _populate();
  }

  @override
  void didUpdateWidget(covariant DailyExpensesEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date ||
        (oldWidget.entry != widget.entry && !_dirty)) {
      _populate();
    }
  }

  void _populate() {
    _fuel.text = _format(widget.entry?.fuelExpense ?? Money.zero);
    _food.text = _format(widget.entry?.foodExpense ?? Money.zero);
    _other.text = _format(widget.entry?.otherExpense ?? Money.zero);
    _dirty = false;
  }

  String _format(Money value) {
    final absolute = value.cents.abs();
    return '${absolute ~/ 100},'
        '${(absolute % 100).toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _fuel.dispose();
    _food.dispose();
    _other.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.entry;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Despesas de hoje',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _field('Combustível (R\$)', _fuel),
            _field('Alimentação (R\$)', _food),
            _field('Outras despesas (R\$)', _other),
            const SizedBox(height: 8),
            Text(
              'Total: ${formatMoney(_parsedTotal)}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: _saving || widget.readOnly ? null : _save,
              child: Text(_saving ? 'Salvando...' : 'Salvar despesas'),
            ),
            if (widget.readOnly)
              const Text('Dia finalizado: despesas bloqueadas.'),
            if (existing != null)
              const Text(
                'Os valores de receita antigos são preservados e serão '
                'reconciliados separadamente no fechamento.',
              ),
          ],
        ),
      ),
    );
  }

  Money? _parseExpense(String value) =>
      value.trim().isEmpty ? Money.zero : _moneyParser.parse(value);

  Money get _parsedTotal {
    final fuel = _parseExpense(_fuel.text);
    final food = _parseExpense(_food.text);
    final other = _parseExpense(_other.text);
    if (fuel == null || food == null || other == null) return Money.zero;
    return fuel + food + other;
  }

  Widget _field(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        readOnly: widget.readOnly,
        decoration: InputDecoration(labelText: label),
        onChanged: (_) => setState(() => _dirty = true),
      ),
    );
  }

  Future<void> _save() async {
    final fuel = _parseExpense(_fuel.text);
    final food = _parseExpense(_food.text);
    final other = _parseExpense(_other.text);
    if (fuel == null ||
        food == null ||
        other == null ||
        fuel.isNegative ||
        food.isNegative ||
        other.isNegative) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Confira os valores das despesas.')),
      );
      return;
    }

    final old = widget.entry;
    final entry = DailyEntry(
      date: widget.date,
      appGross: old?.appGross ?? Money.zero,
      privateAndBonusIncome: old?.privateAndBonusIncome ?? Money.zero,
      fuelExpense: fuel,
      foodExpense: food,
      otherExpense: other,
      odometerDistanceMeters: old?.odometerDistanceMeters ?? 0,
      appTripDistanceMeters: old?.appTripDistanceMeters ?? 0,
      manualDistance: old?.manualDistance ?? false,
      importedSource: old?.importedSource ?? '',
    );
    try {
      setState(() => _saving = true);
      await widget.repository.putEntry(entry);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Despesas salvas no Firebase.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao salvar despesas: $error')),
      );
    }
  }
}
