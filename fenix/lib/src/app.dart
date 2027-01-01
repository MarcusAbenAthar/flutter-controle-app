import 'package:flutter/material.dart';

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
      home: const _FenixBootstrapPage(),
    );
  }
}

class _FenixBootstrapPage extends StatelessWidget {
  const _FenixBootstrapPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.directions_car_filled, size: 48),
                SizedBox(height: 16),
                Text(
                  'Controle',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 8),
                Text(
                  'Núcleo Fênix em construção. Seus dados ainda não foram migrados.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
