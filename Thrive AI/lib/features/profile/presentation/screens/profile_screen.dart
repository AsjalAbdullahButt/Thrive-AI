import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/async_loader.dart';
import '../../../../shared/widgets/confirm_dialog.dart';
import '../../../../shared/widgets/demo_badge.dart';
import '../../../../shared/widgets/outline_button.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../../auth/data/auth_service.dart';
import '../../data/profile_static.dart';
// LIVE: real user fields come from ProfileRepository (/auth/me).
import '../../data/profile_repository.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_menu_item.dart';
import '../widgets/wellness_ring.dart';

/// Profile tab root / hub. The header reflects the real signed-in user
/// (ProfileRepository); the wellness rings and account menu stay static.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.load});

  /// Injectable loader (defaults to the live repository); overridden in tests.
  final Future<ProfileData> Function()? load;

  Future<void> _logout(BuildContext context) async {
    final navigator = Navigator.of(context);
    final ok = await showConfirmDialog(
      context,
      title: 'Log out?',
      message: 'You’ll need to sign in again to access your data.',
      confirmLabel: 'Log Out',
      destructive: true,
    );
    if (!ok) return;
    await GoogleAuthService.instance.signOut();
    unawaited(
      navigator.pushNamedAndRemoveUntil(AppRoutes.home, (route) => false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loader = load ?? ProfileRepository.instance.me;
    return Scaffold(
      body: AsyncLoader<ProfileData>(
        load: loader,
        builder: (context, profile) => _ProfileBody(
          profile: profile,
          onLogout: () => _logout(context),
        ),
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.profile, required this.onLogout});

  final ProfileData profile;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        children: [
          ProfileHeader(
            emoji: ProfileStatic.avatarEmoji,
            name: profile.name,
            subtitle: profile.email,
            onEdit: () => Navigator.pushNamed(context, AppRoutes.editProfile),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 22, 20, bottomInset + 24),
            child: ResponsiveContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Expanded(
                        child: SectionTitle(title: 'Wellness Overview'),
                      ),
                      DemoBadge(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        for (final ring in ProfileStatic.rings)
                          WellnessRing(
                            label: ring.label,
                            value: ring.value,
                            color: ring.color,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const SectionTitle(title: 'Account'),
                  const SizedBox(height: 12),
                  AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        ProfileMenuItem(
                          icon: LucideIcons.user,
                          label: 'Personal Details',
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.personalDetails,
                          ),
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ProfileMenuItem(
                          icon: LucideIcons.fileText,
                          label: 'Medical History',
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.medicalHistory,
                          ),
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ProfileMenuItem(
                          icon: LucideIcons.watch,
                          label: 'Wearable Device',
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.wearableDevice,
                          ),
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ProfileMenuItem(
                          icon: LucideIcons.settings,
                          label: 'Settings',
                          onTap: () =>
                              Navigator.pushNamed(context, AppRoutes.settings),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  OutlineButton(
                    label: 'Log Out',
                    color: AppColors.danger,
                    leadingIcon: LucideIcons.logOut,
                    onPressed: onLogout,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
