import 'package:flutter/material.dart';

import '../data/firebase_session.dart';
import '../presentation/fenix_home_page.dart';
import 'fenix_scope.dart';

/// Initializes identity and binds infrastructure before entering the UI.
class FenixBootstrapPage extends StatefulWidget {
  const FenixBootstrapPage({super.key});

  @override
  State<FenixBootstrapPage> createState() => _FenixBootstrapPageState();
}

class _FenixBootstrapPageState extends State<FenixBootstrapPage> {
  late Future<FirebaseSession> _session;

  @override
  void initState() {
    super.initState();
    _session = FirebaseSession.open();
  }

  void _retry() {
    setState(() {
      _session = FirebaseSession.open();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<FirebaseSession>(
      future: _session,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off, size: 48),
                      const SizedBox(height: 16),
                      const Text(
                        'Não foi possível conectar ao Firebase.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 20),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Nenhum dado será gravado em uma base alternativa. '
                        'Verifique a conexão e tente novamente.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _retry,
                        child: const Text('Tentar novamente'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        return FenixScope(
          session: snapshot.data!,
          child: const FenixHomePage(),
        );
      },
    );
  }
}
