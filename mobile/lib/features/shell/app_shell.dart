import 'package:flutter/material.dart';

import '../history/history_page.dart';
import '../home/home_page.dart';
import '../profile/profile_page.dart';
import '../workouts/workouts_page.dart';
import '../dashboard/presentation/home_tab.dart';

class AppShell extends StatefulWidget {
  const AppShell({this.homeAnatomyBuilder, super.key});

  final AnatomyBuilder? homeAnatomyBuilder;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final List<Widget> _pages;

  static const _destinations = <NavigationDestination>[
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home),
      label: 'Home',
    ),
    NavigationDestination(
      icon: Icon(Icons.fitness_center_outlined),
      selectedIcon: Icon(Icons.fitness_center),
      label: 'Workouts',
    ),
    NavigationDestination(
      icon: Icon(Icons.history_outlined),
      selectedIcon: Icon(Icons.history),
      label: 'History',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: 'Profile',
    ),
  ];

  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _pages = [
      HomePage(anatomyBuilder: widget.homeAnatomyBuilder),
      const WorkoutsPage(),
      const HistoryPage(),
      const ProfilePage(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('app-shell'),
      body: IndexedStack(index: _selectedIndex, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: _destinations,
      ),
    );
  }
}
