import 'package:material_ui/material_ui.dart';

import 'composition/fenix_bootstrap.dart';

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
      home: const FenixBootstrapPage(),
    );
  }
}
