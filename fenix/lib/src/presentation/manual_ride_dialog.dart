import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../application/manual_ride_factory.dart';
import '../domain/brazilian_quantity_parser.dart';
import '../domain/money.dart';
import '../domain/money_parser.dart';
import '../domain/trip.dart';

class ManualRideDialog extends StatefulWidget {
  const ManualRideDialog({super.key});

  @override
  State<ManualRideDialog> createState() => _ManualRideDialogState();
}

class _ManualRideDialogState extends State<ManualRideDialog> {
  final _formKey = GlobalKey<FormState>();
  final _fare = TextEditingController();
  final _pickupKm = TextEditingController();
  final _tripKm = TextEditingController();
  final _durationMinutes = TextEditingController();
  final _originNeighborhood = TextEditingController();
  final _originMunicipality = TextEditingController();
  final _originUf = TextEditingController();
  final _destinationNeighborhood = TextEditingController();
  final _destinationMunicipality = TextEditingController();
  final _destinationUf = TextEditingController();
  final _moneyParser = const BrazilianMoneyParser();
  final _quantityParser = const BrazilianQuantityParser();
  RidePlatform _platform = RidePlatform.uber;

  @override
  void dispose() {
    _fare.dispose();
    _pickupKm.dispose();
    _tripKm.dispose();
    _durationMinutes.dispose();
    _originNeighborhood.dispose();
    _originMunicipality.dispose();
    _originUf.dispose();
    _destinationNeighborhood.dispose();
    _destinationMunicipality.dispose();
    _destinationUf.dispose();
    super.dispose();
  }

  Money? _parsedFare() => _moneyParser.parse(_fare.text);

  int? _parsedPickupMeters() =>
      _quantityParser.parseScaled(_pickupKm.text, scale: 3);

  int? _parsedTripMeters() =>
      _quantityParser.parseScaled(_tripKm.text, scale: 3);

  int? _parsedDurationSeconds() {
    final minutes = _quantityParser.parseScaled(
      _durationMinutes.text,
      scale: 0,
    );
    if (minutes == null || minutes <= 0 || minutes > 1440) return null;
    return minutes * 60;
  }

  String? _validateLocality(
    String neighborhood,
    String municipality,
    String uf,
  ) {
    final values = [neighborhood.trim(), municipality.trim(), uf.trim()];
    if (values.every((value) => value.isEmpty)) return null;
    if (values.any((value) => value.isEmpty)) {
      return 'Preencha bairro, município e UF ou deixe os três vazios.';
    }
    if (!RegExp(r'^[A-Za-z]{2}$').hasMatch(uf.trim())) {
      return 'Informe a UF com duas letras.';
    }
    return null;
  }

  Locality? _locality(
    TextEditingController neighborhood,
    TextEditingController municipality,
    TextEditingController uf,
  ) {
    if (neighborhood.text.trim().isEmpty &&
        municipality.text.trim().isEmpty &&
        uf.text.trim().isEmpty) {
      return null;
    }
    return Locality(
      neighborhood: neighborhood.text.trim(),
      municipality: municipality.text.trim(),
      stateCode: uf.text.trim().toUpperCase(),
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final fare = _parsedFare();
    final pickupMeters = _parsedPickupMeters();
    final tripMeters = _parsedTripMeters();
    final durationSeconds = _parsedDurationSeconds();
    if (fare == null ||
        pickupMeters == null ||
        tripMeters == null ||
        durationSeconds == null) {
      return;
    }

    final finishedAt = DateTime.now().toUtc();
    final startedAt = finishedAt.subtract(
      Duration(seconds: durationSeconds),
    );
    try {
      final ride = const ManualRideFactory().create(
        id: Uuid().v4(),
        platform: _platform,
        fare: fare,
        pickupDistanceMeters: pickupMeters,
        tripDistanceMeters: tripMeters,
        durationSeconds: durationSeconds,
        startedAt: startedAt,
        finishedAt: finishedAt,
        pickupLocality: _locality(
          _originNeighborhood,
          _originMunicipality,
          _originUf,
        ),
        destinationLocality: _locality(
          _destinationNeighborhood,
          _destinationMunicipality,
          _destinationUf,
        ),
      );
      Navigator.of(context).pop(ride);
    } on ArgumentError catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dados inválidos: ${error.message}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adicionar corrida manual'),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<RidePlatform>(
                  initialValue: _platform,
                  decoration: const InputDecoration(labelText: 'Plataforma'),
                  items: const [
                    DropdownMenuItem(
                      value: RidePlatform.uber,
                      child: Text('Uber'),
                    ),
                    DropdownMenuItem(
                      value: RidePlatform.ninetyNine,
                      child: Text('99'),
                    ),
                    DropdownMenuItem(
                      value: RidePlatform.private,
                      child: Text('Particular'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _platform = value);
                  },
                ),
                _field(
                  controller: _fare,
                  label: 'Valor total (R\\$)',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (_) => _parsedFare()?.isPositive == true
                      ? null
                      : 'Informe um valor positivo.',
                ),
                _field(
                  controller: _pickupKm,
                  label: 'Distância até embarque (km)',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (_) => _parsedPickupMeters() == null
                      ? 'Informe uma distância válida.'
                      : null,
                ),
                _field(
                  controller: _tripKm,
                  label: 'Distância da viagem (km)',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (_) {
                    final value = _parsedTripMeters();
                    return value == null || value <= 0
                        ? 'A distância da viagem deve ser maior que zero.'
                        : null;
                  },
                ),
                _field(
                  controller: _durationMinutes,
                  label: 'Duração (minutos)',
                  keyboardType: TextInputType.number,
                  validator: (_) => _parsedDurationSeconds() == null
                      ? 'Informe de 1 a 1440 minutos.'
                      : null,
                ),
                const Divider(height: 28),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Embarque (opcional)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                _field(
                  controller: _originNeighborhood,
                  label: 'Bairro de embarque',
                ),
                _field(
                  controller: _originMunicipality,
                  label: 'Município de embarque',
                ),
                _field(
                  controller: _originUf,
                  label: 'UF de embarque',
                  validator: (_) => _validateLocality(
                    _originNeighborhood.text,
                    _originMunicipality.text,
                    _originUf.text,
                  ),
                ),
                const Divider(height: 28),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Destino (opcional)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                _field(
                  controller: _destinationNeighborhood,
                  label: 'Bairro de destino',
                ),
                _field(
                  controller: _destinationMunicipality,
                  label: 'Município de destino',
                ),
                _field(
                  controller: _destinationUf,
                  label: 'UF de destino',
                  validator: (_) => _validateLocality(
                    _destinationNeighborhood.text,
                    _destinationMunicipality.text,
                    _destinationUf.text,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'A corrida será salva como concluída e confirmada '
                  'manualmente. Nenhum dado será inferido da plataforma.',
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Salvar corrida'),
        ),
      ],
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        inputFormatters: keyboardType == TextInputType.number
            ? [FilteringTextInputFormatter.digitsOnly]
            : null,
        decoration: InputDecoration(labelText: label),
        validator: validator,
      ),
    );
  }
}
