import 'package:flutter/material.dart';

import '../../core/theme/gym_typography.dart';
import '../../core/theme/gym_theme.dart';
import '../dashboard/presentation/home_tab.dart';
import '../history/progress_screen.dart';
import '../home/home_page.dart';
import '../profile/profile_page.dart';
import '../workouts/workouts_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({this.homeAnatomyBuilder, super.key});

  final AnatomyBuilder? homeAnatomyBuilder;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final List<Widget> _pages;
  final _progressKey = GlobalKey<ProgressScreenState>();

  static const _destinations = <NavigationDestination>[
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home),
      label: 'Home',
    ),
    NavigationDestination(
      icon: Icon(Icons.show_chart),
      selectedIcon: Icon(Icons.show_chart),
      label: 'Progress',
    ),
    NavigationDestination(
      icon: Icon(Icons.fitness_center_outlined),
      selectedIcon: Icon(Icons.fitness_center),
      label: 'Workouts',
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
      Theme(
        data: buildGymTheme(Brightness.dark),
        child: ProgressScreen(key: _progressKey),
      ),
      const WorkoutsPage(),
      const ProfilePage(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('app-shell'),
      body: IndexedStack(index: _selectedIndex, children: _pages),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: const Color(0xFF080810),
          surfaceTintColor: Colors.transparent,
          indicatorColor: Colors.transparent,
          elevation: 0,
          height: 80,
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected
                  ? const Color(0xFFFF4B16)
                  : const Color(0xFF6B6880),
              size: 27,
            );
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return GymTypography.display(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected
                  ? const Color(0xFFFF4B16)
                  : const Color(0xFF6B6880),
            );
          }),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            if (index == 1) {
              _progressKey.currentState?.closeDetail();
              _progressKey.currentState?.refresh();
            }
            setState(() => _selectedIndex = index);
          },
          destinations: _destinations,
        ),
      ),
    );
  }
}
