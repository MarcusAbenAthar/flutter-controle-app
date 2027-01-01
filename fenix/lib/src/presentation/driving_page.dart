import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../platform/android_voice_gateway.dart';

/// Voice interaction is deliberately advisory: recognition never writes
/// financial data or accepts a ride without an explicit user action.
class FenixDrivingPage extends StatefulWidget {
  const FenixDrivingPage({super.key});

  @override
  State<FenixDrivingPage> createState() => _FenixDrivingPageState();
}

class _FenixDrivingPageState extends State<FenixDrivingPage> {
  final AndroidVoiceGateway _voice = const AndroidVoiceGateway();
  bool _busy = false;
  String? _recognizedText;
  String? _feedback;

  Future<void> _listen() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _feedback = null;
      _recognizedText = null;
    });
    try {
      final permitted = await _voice.requestMicrophonePermission();
      if (!permitted) {
        if (mounted) {
          setState(() {
            _feedback = 'Permissão de microfone não concedida.';
          });
        }
        return;
      }
      final text = await _voice.listen();
      if (!mounted) return;
      setState(() {
        _recognizedText = text?.trim().isNotEmpty == true ? text!.trim() : null;
        _feedback = _recognizedText == null
            ? 'Não foi possível reconhecer a fala. Tente novamente.'
            : 'Texto reconhecido. Nenhum dado financeiro foi alterado.';
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _feedback = switch (error.code) {
          'sem_permissao' => 'Permissão de microfone não concedida.',
          'nao_entendi' => 'Não consegui entender. Tente novamente.',
          'indisponivel' =>
            'Reconhecimento de voz indisponível neste aparelho.',
          _ => 'Falha no reconhecimento de voz (' + error.code + ').',
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _feedback = 'Não foi possível iniciar o reconhecimento.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _speakSummary() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      await _voice.speak(
        'Modo dirigindo. A leitura de voz é auxiliar. '
        'Nenhuma corrida será aceita ou lançada automaticamente.',
      );
      if (mounted) {
        setState(() => _feedback = 'Resumo falado.');
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _feedback = 'Falha na síntese de voz (' + error.code + ').',
        );
      }
    } catch (_) {
      if (mounted) setState(() => _feedback = 'Síntese de voz indisponível.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    unawaited(_voice.stopListening());
    unawaited(_voice.stopSpeaking());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Modo dirigindo')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Icon(Icons.directions_car_filled_outlined, size: 52),
          const SizedBox(height: 12),
          Text(
            'Interação por voz',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Use a voz para registrar uma observação enquanto estiver parado '
            'em segurança. O reconhecimento não aceita corridas, não altera '
            'valores e não grava dados financeiros automaticamente.',
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _busy ? null : _listen,
            icon: const Icon(Icons.mic),
            label: const Text('Ouvir comando'),
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : _speakSummary,
            icon: const Icon(Icons.volume_up_outlined),
            label: const Text('Ouvir orientação'),
          ),
          if (_busy) ...[
            const SizedBox(height: 12),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_recognizedText != null) ...[
            const SizedBox(height: 20),
            Text(
              'Texto reconhecido',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            SelectableText(_recognizedText!),
            const SizedBox(height: 8),
            const Text(
              'Este texto é apenas uma transcrição. Revise e registre '
              'manualmente qualquer informação necessária.',
            ),
          ],
          if (_feedback != null) ...[
            const SizedBox(height: 16),
            Text(_feedback!, textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}
