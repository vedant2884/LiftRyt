import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The bottom-navigation shell wrapping every top-level tab. Built for
/// [StatefulShellRoute.indexedStack] so each tab keeps its own navigation
/// stack and scroll position when switching away and back.
class AppScaffold extends StatelessWidget {
  const AppScaffold({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.space_dashboard_outlined),
      label: 'Dashboard',
    ),
    NavigationDestination(icon: Icon(Icons.add_circle_outline), label: 'Log'),
    NavigationDestination(
      icon: Icon(Icons.fitness_center_outlined),
      label: 'Library',
    ),
    NavigationDestination(
      icon: Icon(Icons.insights_outlined),
      label: 'Insights',
    ),
    NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        destinations: _destinations,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
      ),
    );
  }
}
