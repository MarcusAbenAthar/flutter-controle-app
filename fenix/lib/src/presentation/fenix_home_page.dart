import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/day_closing_finalizer.dart';
import '../application/day_closing_reconciler.dart';
import '../application/financial_repository.dart';
import '../application/ride_repository.dart';
import '../application/sync_metadata.dart';
import '../domain/brazilian_quantity_parser.dart';
import '../domain/daily_entry.dart';
import '../domain/day_closing.dart';
import '../domain/ride_reports.dart';
import 'daily_expenses_editor.dart';
import 'financial_providers.dart';
import 'formatters.dart';
import 'ride_providers.dart';

/// Today's overview and reconciled daily close.
class FenixHomePage extends ConsumerWidget {
  const FenixHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rideRepository = ref.watch(rideRepositoryProvider);
    final financialRepository = ref.watch(financialRepositoryProvider);

    return StreamBuilder<SyncedCollection<SyncedRide>>(
      stream: rideRepository.watchRideCollection(),
      builder: (context, rideSnapshot) {
        if (rideSnapshot.hasError) {
          return const Center(
            child: Text('Erro ao carregar corridas do Firestore.'),
          );
        }
        if (!rideSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        return StreamBuilder<SyncedCollection<SyncedValue<DailyEntry>>>(
          stream: financialRepository.watchEntryCollection(),
          builder: (context, entrySnapshot) {
            if (entrySnapshot.hasError) {
              return const Center(
                child: Text('Erro ao carregar lançamentos financeiros.'),
              );
            }
            if (!entrySnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final now = DateTime.now();
            final date = _dateKey(now);
            final startOfDay = DateTime(now.year, now.month, now.day);
            final endOfDay = startOfDay.add(const Duration(days: 1));
            final serverRides = rideSnapshot.data!.values
                .where((item) => !item.hasPendingWrites)
                .map((item) => item.ride)
                .toList(growable: false);
            final registeredToday = serverRides.where((ride) {
              final createdAt = DateTime.fromMillisecondsSinceEpoch(
                ride.createdAtUtcMs,
                isUtc: true,
              ).toLocal();
              return !createdAt.isBefore(startOfDay) &&
                  createdAt.isBefore(endOfDay);
            }).length;
            final summary = RideReportSummary.calculate(
              rides: serverRides,
              now: now,
              period: RideReportPeriod.today,
            );

            return StreamBuilder<List<SyncedValue<DayClosing>>>(
              stream: financialRepository.watchClosings(),
              builder: (context, closingSnapshot) {
                if (closingSnapshot.hasError) {
                  return const Center(
                    child: Text('Erro ao carregar fechamentos.'),
                  );
                }
                if (!closingSnapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                DayClosing? finalizedClosing;
                for (final item in closingSnapshot.data!) {
                  if (item.value.date == date) {
                    finalizedClosing = item.value;
                    break;
                  }
                }
                final isFinalized = finalizedClosing != null;

                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      'Resumo de hoje',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 16),
                    _TodayMetric(
                      label: 'Corridas registradas hoje',
                      value: '$registeredToday',
                    ),
                    _TodayMetric(
                      label: 'Corridas de app confirmadas',
                      value: '${summary.overall.rideCount}',
                    ),
                    _TodayMetric(
                      label: 'Faturamento confirmado — Uber e 99',
                      value: formatMoney(summary.overall.gross),
                    ),
                    _TodayMetric(
                      label: 'Distância das viagens de app',
                      value: formatDistance(summary.overall.tripDistanceMeters),
                    ),
                    _TodayMetric(
                      label: 'Corridas particulares confirmadas',
                      value: '${summary.privateRides.rideCount}',
                    ),
                    _TodayMetric(
                      label: 'Receita particular (separada)',
                      value: formatMoney(summary.privateRides.gross),
                    ),
                    const SizedBox(height: 16),
                    DailyExpensesEditor(
                      date: date,
                      readOnly: isFinalized,
                      repository: financialRepository,
                      entry: _entryForDate(entrySnapshot.data!.values, date),
                    ),
                    const SizedBox(height: 16),
                    _DailyClosingPanel(
                      date: date,
                      finalizedClosing: finalizedClosing,
                      rides: rideSnapshot.data!,
                      entries: entrySnapshot.data!,
                      financialRepository: financialRepository,
                    ),
                    if (rideSnapshot.data!.values.any(
                      (item) => item.hasPendingWrites,
                    ))
                      const Text('Existem corridas aguardando sincronização.'),
                    if (rideSnapshot.data!.isFromCache ||
                        entrySnapshot.data!.isFromCache)
                      const Text(
                        'Parte dos dados veio do cache; o fechamento ficará '
                        'bloqueado até a confirmação do servidor.',
                      ),
                    const SizedBox(height: 12),
                    const Text(
                      'O faturamento de Uber e 99 não inclui corridas '
                      'particulares. Somente corridas concluídas, confirmadas '
                      'e com distância positiva entram nos totais.',
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  static String _dateKey(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  static DailyEntry? _entryForDate(
    List<SyncedValue<DailyEntry>> entries,
    String date,
  ) {
    for (final entry in entries) {
      if (entry.value.date == date) return entry.value;
    }
    return null;
  }
}

class _DailyClosingPanel extends ConsumerStatefulWidget {
  const _DailyClosingPanel({
    required this.date,
    required this.finalizedClosing,
    required this.rides,
    required this.entries,
    required this.financialRepository,
  });

  final String date;
  final DayClosing? finalizedClosing;
  final SyncedCollection<SyncedRide> rides;
  final SyncedCollection<SyncedValue<DailyEntry>> entries;
  final FinancialRepository financialRepository;

  @override
  ConsumerState<_DailyClosingPanel> createState() => _DailyClosingPanelState();
}

class _DailyClosingPanelState extends ConsumerState<_DailyClosingPanel> {
  final _initialOdometer = TextEditingController();
  final _odometer = TextEditingController();
  final _quantityParser = const BrazilianQuantityParser();
  LegacyIncomeResolution _appLegacyResolution =
      LegacyIncomeResolution.unresolved;
  LegacyIncomeResolution _privateLegacyResolution =
      LegacyIncomeResolution.unresolved;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _restoreFinalizedReadings();
  }

  @override
  void didUpdateWidget(covariant _DailyClosingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date) {
      _initialOdometer.clear();
      _odometer.clear();
      _appLegacyResolution = LegacyIncomeResolution.unresolved;
      _privateLegacyResolution = LegacyIncomeResolution.unresolved;
    }
    if (oldWidget.finalizedClosing != widget.finalizedClosing) {
      _restoreFinalizedReadings();
    }
  }

  void _restoreFinalizedReadings() {
    final closing = widget.finalizedClosing;
    if (closing == null) {
      _initialOdometer.clear();
      _odometer.clear();
      return;
    }
    _initialOdometer.text = _formatOdometer(closing.initialOdometerMeters);
    _odometer.text = _formatOdometer(closing.finalOdometerMeters);
  }

  String _formatOdometer(int meters) {
    if (meters == 0) return 'Não registrado';
    final kilometers = meters ~/ 1000;
    final remainder = (meters % 1000).toString().padLeft(3, '0');
    return '$kilometers,$remainder';
  }

  @override
  void dispose() {
    _initialOdometer.dispose();
    _odometer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final initialMeters =
        _quantityParser.parseScaled(_initialOdometer.text, scale: 3) ?? 0;
    final meters = _quantityParser.parseScaled(_odometer.text, scale: 3) ?? 0;
    final reconciliation = const DayClosingReconciler().reconcile(
      date: widget.date,
      rides: widget.rides,
      entries: widget.entries,
      finalOdometerMeters: meters,
      initialOdometerMeters: initialMeters,
      appLegacyIncomeResolution: _appLegacyResolution,
      privateLegacyIncomeResolution: _privateLegacyResolution,
    );
    final entry = FenixHomePage._entryForDate(
      widget.entries.values,
      widget.date,
    );
    final hasLegacyApp = entry?.appGross.isPositive ?? false;
    final hasLegacyPrivate = entry?.privateAndBonusIncome.isPositive ?? false;
    final closing = widget.finalizedClosing ?? reconciliation.preview.closing;
    final isFinalized = widget.finalizedClosing != null;
    final canFinalize =
        !isFinalized &&
        !_saving &&
        initialMeters > 0 &&
        meters > initialMeters &&
        reconciliation.canFinalize;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Fechamento diário',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _initialOdometer,
              enabled: !isFinalized,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Hodômetro inicial (km)',
                helperText: 'Leitura no início do expediente.',
              ),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _odometer,
              enabled: !isFinalized,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Hodômetro final (km)',
                helperText:
                    'Informe a leitura do painel, não a distância do dia.',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            _ClosingLine(
              'Receita Uber e 99',
              formatMoney(closing.confirmedAppGross),
            ),
            _ClosingLine(
              'Receita particular',
              formatMoney(closing.confirmedPrivateGross),
            ),
            if (!isFinalized && hasLegacyApp) ...[
              const SizedBox(height: 8),
              const Text('Valor manual antigo de aplicativos:'),
              DropdownButton<LegacyIncomeResolution>(
                value: _appLegacyResolution,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(
                    value: LegacyIncomeResolution.unresolved,
                    child: Text('Revisar antes de fechar'),
                  ),
                  DropdownMenuItem(
                    value: LegacyIncomeResolution.confirmedDuplicate,
                    child: Text('É duplicado — não somar'),
                  ),
                  DropdownMenuItem(
                    value: LegacyIncomeResolution.supplemental,
                    child: Text('É receita adicional — somar'),
                  ),
                ],
                onChanged: (value) => setState(() {
                  _appLegacyResolution =
                      value ?? LegacyIncomeResolution.unresolved;
                }),
              ),
            ],
            if (!isFinalized && hasLegacyPrivate) ...[
              const SizedBox(height: 8),
              const Text('Valor manual antigo particular/bonificação:'),
              DropdownButton<LegacyIncomeResolution>(
                value: _privateLegacyResolution,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(
                    value: LegacyIncomeResolution.unresolved,
                    child: Text('Revisar antes de fechar'),
                  ),
                  DropdownMenuItem(
                    value: LegacyIncomeResolution.confirmedDuplicate,
                    child: Text('É duplicado — não somar'),
                  ),
                  DropdownMenuItem(
                    value: LegacyIncomeResolution.supplemental,
                    child: Text('É receita adicional — somar'),
                  ),
                ],
                onChanged: (value) => setState(() {
                  _privateLegacyResolution =
                      value ?? LegacyIncomeResolution.unresolved;
                }),
              ),
            ],
            const Divider(height: 24),
            _ClosingLine(
              'Receita adicional classificada',
              formatMoney(closing.manualAdditionalIncome),
            ),
            _ClosingLine('Despesas', formatMoney(closing.expenses)),
            _ClosingLine('Resultado líquido', formatMoney(closing.netResult)),
            _ClosingLine('Corridas confirmadas', '${closing.rideCount}'),
            _ClosingLine(
              'Km rodados pelo hodômetro',
              formatDistance(closing.odometerDistanceMeters),
            ),
            _ClosingLine(
              'Distância registrada nas corridas',
              formatDistance(closing.totalRideDistanceMeters),
            ),
            if (reconciliation.pendingRideCount > 0 ||
                reconciliation.hasPendingEntry)
              const Text('Há alterações pendentes de sincronização.'),
            if (reconciliation.hasCachedData)
              const Text('Aguardando leitura confirmada do servidor.'),
            if (isFinalized)
              const Text(
                'Este dia já foi finalizado. Reabra-o explicitamente para '
                'alterar.',
              ),
            if (!isFinalized && reconciliation.preview.legacyIncomeNeedsReview)
              const Text(
                'Classifique os valores manuais antigos para continuar.',
              ),
            const SizedBox(height: 12),
            if (isFinalized)
              FilledButton.tonal(
                onPressed: _saving ? null : _reopen,
                child: const Text('Reabrir fechamento'),
              ),
            FilledButton.icon(
              onPressed: canFinalize ? () => _finalize(reconciliation) : null,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.lock_outline),
              label: Text(_saving ? 'Fechando...' : 'Finalizar dia'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _reopen() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reabrir fechamento?'),
        content: const Text(
          'O snapshot será removido. Corridas e lançamentos permanecerão '
          'salvos e poderão ser reconciliados novamente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reabrir'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.financialRepository.deleteClosing(widget.date);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Fechamento reaberto.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível reabrir: $error')),
      );
    }
  }

  Future<void> _finalize(DayClosingReconciliation reconciliation) async {
    setState(() => _saving = true);
    try {
      await DayClosingFinalizer(
        widget.financialRepository,
      ).finalize(reconciliation);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dia finalizado e salvo no Firebase.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível finalizar: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _ClosingLine extends StatelessWidget {
  const _ClosingLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(value, style: Theme.of(context).textTheme.titleSmall),
      ],
    ),
  );
}

class _TodayMetric extends StatelessWidget {
  const _TodayMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text(label),
        trailing: Text(value, style: Theme.of(context).textTheme.titleMedium),
      ),
    );
  }
}
