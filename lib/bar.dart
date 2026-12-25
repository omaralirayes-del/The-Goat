import 'package:material_ui/material_ui.dart';

class GoatBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const GoatBottomBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const Color _brandGreen = Color(0xFF026806);
  static const Color _surfaceDark = Color(0xFF131A14);
  static const Color _pillGlow = Color(0xFF059E0B);

  @override
  Widget build(BuildContext context) {
    final items = const [
      (icon: Icons.leaderboard_rounded, label: 'Leaderboard'), // 0 - يسار
      (icon: Icons.home_rounded, label: 'Home'),               // 1 - منتصف
      (icon: Icons.person_rounded, label: 'Profile'),         // 2 - يمين
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Material(
          color: _surfaceDark,
          elevation: 10,
          shadowColor: Colors.black.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
            side: BorderSide(
              color: Colors.white.withValues(alpha: 0.09),
              width: 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: List.generate(items.length, (i) {
                final isSelected = i == currentIndex;
                final item = items[i];

                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    splashColor: _brandGreen.withValues(alpha: 0.25),
                    highlightColor: _brandGreen.withValues(alpha: 0.12),
                    onTap: () {
                      if (!isSelected) onTap(i);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      padding: EdgeInsets.symmetric(
                        vertical: isSelected ? 10 : 8,
                        horizontal: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: isSelected
                            ? const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [_pillGlow, _brandGreen],
                              )
                            : null,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: _brandGreen.withValues(alpha: 0.45),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedScale(
                            scale: isSelected ? 1.12 : 1.0,
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutBack,
                            child: Icon(
                              item.icon,
                              size: 22,
                              color: isSelected ? Colors.white : Colors.white60,
                            ),
                          ),
                          const SizedBox(height: 3),
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                            style: TextStyle(
                              fontSize: isSelected ? 12 : 11,
                              fontWeight:
                                  isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected ? Colors.white : Colors.white60,
                              letterSpacing: 0.2,
                            ),
                            child: Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(height: 2),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            height: 3,
                            width: isSelected ? 16 : 0,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

void goToMainTab(
  BuildContext context,
  int index, {
  required Widget homePage,
  required Widget leaderboardPage,
  required Widget profilePage,
  int currentIndex = 1,
}) {
  if (!context.mounted || index == currentIndex) return;

  final Widget target = switch (index) {
    0 => leaderboardPage,
    1 => homePage,
    _ => profilePage,
  };

  Navigator.push(
    context,
    PageRouteBuilder(
      pageBuilder: (_, __, ___) => target,
      transitionDuration: const Duration(milliseconds: 180),
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}