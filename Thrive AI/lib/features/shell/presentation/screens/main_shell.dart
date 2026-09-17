import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/auth/auth_session.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../chat/presentation/screens/chat_screen.dart';
import '../../../dashboard/presentation/screens/dashboard_screen.dart';
import '../../../dashboard/presentation/widgets/quick_log_sheet.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../vitals/presentation/screens/vitals_screen.dart';

/// Hosts the four persistent tabs in an [IndexedStack] with a custom bottom
/// navigation bar and a raised center button that opens the quick-log sheet.
///
/// Guards itself against being reached without a valid session: every route
/// to authenticated content passes through here, so this is the single choke
/// point where a stray navigation (a bug, a deep link, a future screen that
/// forgets to check auth) gets bounced back to the entry screen instead of
/// silently rendering user data.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  MoodOption _mood = moodOptions[2]; // Calm

  @override
  void initState() {
    super.initState();
    if (!AuthSession.instance.isLoggedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.home,
          (route) => false,
        );
      });
    }
  }

  Future<void> _openQuickLog() async {
    final mood = await QuickLogSheet.show(context);
    if (!mounted || mood == null) return;
    setState(() => _mood = mood);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Mood logged: ${mood.label}')));
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthSession.instance.isLoggedIn) {
      // Unauthenticated: render nothing while the post-frame redirect (queued
      // in initState) takes effect, instead of building the tabs.
      return const Scaffold(body: SizedBox.shrink());
    }

    final tabs = [
      DashboardScreen(mood: _mood),
      const VitalsScreen(),
      ChatScreen(moodEmoji: _mood.emoji, moodLabel: _mood.label),
      const ProfileScreen(),
    ];

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _index = 0);
      },
      child: Scaffold(
        body: IndexedStack(index: _index, children: tabs),
        bottomNavigationBar: _BottomNav(
          currentIndex: _index,
          onSelect: (i) {
            HapticFeedback.selectionClick();
            setState(() => _index = i);
          },
          onCenter: _openQuickLog,
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.currentIndex,
    required this.onSelect,
    required this.onCenter,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onCenter;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
        boxShadow: AppShadows.small,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              _NavItem(
                icon: LucideIcons.home,
                label: 'Home',
                active: currentIndex == 0,
                onTap: () => onSelect(0),
              ),
              _NavItem(
                icon: LucideIcons.activity,
                label: 'Vitals',
                active: currentIndex == 1,
                onTap: () => onSelect(1),
              ),
              _CenterButton(onTap: onCenter),
              _NavItem(
                icon: LucideIcons.messageCircle,
                label: 'Chat',
                active: currentIndex == 2,
                onTap: () => onSelect(2),
              ),
              _NavItem(
                icon: LucideIcons.user,
                label: 'Profile',
                active: currentIndex == 3,
                onTap: () => onSelect(3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.teal : AppColors.textLight;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTypography.caption.copyWith(
                color: color,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterButton extends StatelessWidget {
  const _CenterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Semantics(
          button: true,
          label: 'Log mood',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                gradient: AppGradients.primary,
                shape: BoxShape.circle,
                boxShadow: AppShadows.card,
              ),
              child: const Icon(
                LucideIcons.plus,
                color: AppColors.white,
                size: 26,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
