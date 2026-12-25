import 'package:chance/bar.dart';
import 'package:flutter/material.dart';

class MainShell extends StatefulWidget {
  final int initialIndex;
  final Widget leaderboardPage;
  final Widget homePage;
  final Widget profilePage;

  const MainShell({
    super.key,
    this.initialIndex = 1, // الهوم في النص افتراضيًا
    required this.leaderboardPage,
    required this.homePage,
    required this.profilePage,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      widget.leaderboardPage, // 0 - يسار
      widget.homePage,        // 1 - منتصف (البداية)
      widget.profilePage,     // 2 - يمين
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF0B110C),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        child: KeyedSubtree(
          key: ValueKey<int>(_currentIndex),
          child: pages[_currentIndex],
        ),
      ),
      bottomNavigationBar: GoatBottomBar(
        currentIndex: _currentIndex,
        onTap: (newIndex) {
          if (newIndex == _currentIndex) return;
          setState(() => _currentIndex = newIndex);
        },
      ),
    );
  }
}