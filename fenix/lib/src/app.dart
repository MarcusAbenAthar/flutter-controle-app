import 'package:flutter/material.dart';

import 'data/firebase_session.dart';
import 'data/firestore_ride_repository.dart';

class ControleFenixApp extends StatelessWidget {
  const ControleFenixApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Controle',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF18D6B0),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0F1115),
        useMaterial3: true,
      ),
      home: const _FirebaseBootstrapPage(),
    );
  }
}

class _FirebaseBootstrapPage extends StatefulWidget {
  const _FirebaseBootstrapPage();

  @override
  State<_FirebaseBootstrapPage> createState() => _FirebaseBootstrapPageState();
}

class _FirebaseBootstrapPageState extends State<_FirebaseBootstrapPage> {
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
        return _FenixHomePage(session: snapshot.data!);
      },
    );
  }
}

class _FenixHomePage extends StatelessWidget {
  const _FenixHomePage({required this.session});

  final FirebaseSession session;

  @override
  Widget build(BuildContext context) {
    final repository = FirestoreRideRepository(session);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Controle'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Icon(
                Icons.cloud_done,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
      body: StreamBuilder(
        stream: repository.watchRides(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Erro ao carregar corridas do Firestore.'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final rides = snapshot.data!;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.directions_car_filled, size: 48),
                  const SizedBox(height: 16),
                  const Text(
                    'Núcleo Fênix conectado ao Firebase',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text('${rides.length} corridas carregadas'),
                  const SizedBox(height: 8),
                  Text(
                    'UID: ${session.uid}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
