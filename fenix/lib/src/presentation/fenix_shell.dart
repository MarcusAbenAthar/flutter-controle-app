import 'package:flutter/material.dart';

import '../platform/android_voice_gateway.dart';
import 'account_page.dart';
import 'driving_page.dart';
import 'budget_page.dart';
import 'fenix_home_page.dart';
import 'reports_page.dart';
import 'rides_page.dart';

class FenixShell extends StatefulWidget {
  const FenixShell({super.key});

  @override
  State<FenixShell> createState() => _FenixShellState();
}

class _FenixShellState extends State<FenixShell> {
  int _selectedIndex = 0;

  static const _titles = [
    'Hoje',
    'Corridas',
    'Orçamento',
    'Relatórios',
    'Conta',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: [
          IconButton(
            tooltip: 'Modo dirigindo',
            icon: const Icon(Icons.record_voice_over_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const FenixDrivingPage(),
                ),
              );
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: const [
          FenixHomePage(),
          FenixRidesPage(),
          FenixBudgetPage(),
          FenixReportsPage(),
          FenixAccountPage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            key: ValueKey('tab-today'),
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Hoje',
          ),
          NavigationDestination(
            key: ValueKey('tab-rides'),
            icon: Icon(Icons.directions_car_outlined),
            selectedIcon: Icon(Icons.directions_car),
            label: 'Corridas',
          ),
          NavigationDestination(
            key: ValueKey('tab-budget'),
            icon: Icon(Icons.calculate_outlined),
            selectedIcon: Icon(Icons.calculate),
            label: 'Orçamento',
          ),
          NavigationDestination(
            key: ValueKey('tab-reports'),
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Relatórios',
          ),
          NavigationDestination(
            key: ValueKey('tab-account'),
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Conta',
          ),
        ],
      ),
    );
  }
}
