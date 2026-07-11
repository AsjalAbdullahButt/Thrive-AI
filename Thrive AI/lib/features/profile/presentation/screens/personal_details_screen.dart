import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/async_loader.dart';
import '../../../../shared/widgets/demo_badge.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../data/profile_static.dart';
// LIVE: real user fields come from ProfileRepository (/auth/me).
import '../../data/profile_repository.dart';
import '../widgets/info_row.dart';
import '../widgets/profile_header.dart';
import '../widgets/wellness_ring.dart';

/// Read-only personal details. Email / Gender / Age come from the live user;
/// fields with no backend source (phone, blood type, height, weight) show
/// static placeholders from [ProfileStatic] until the backend models them.
class PersonalDetailsScreen extends StatelessWidget {
  const PersonalDetailsScreen({super.key, this.load});

  /// Injectable loader (defaults to the live repository); overridden in tests.
  final Future<ProfileData> Function()? load;

  @override
  Widget build(BuildContext context) {
    final loader = load ?? ProfileRepository.instance.me;
    return Scaffold(
      body: AsyncLoader<ProfileData>(
        load: loader,
        builder: (context, profile) => _DetailsBody(profile: profile),
      ),
    );
  }
}

class _DetailsBody extends StatelessWidget {
  const _DetailsBody({required this.profile});

  final ProfileData profile;

  static int? _ageFrom(DateTime? dob) {
    if (dob == null) return null;
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age -= 1;
    }
    return age >= 0 ? age : null;
  }

  @override
  Widget build(BuildContext context) {
    const device = ProfileStatic.device;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final name = profile.name;
    final email = profile.email;
    final gender = (profile.gender != null && profile.gender!.isNotEmpty)
        ? profile.gender!
        : '—';
    final age = _ageFrom(profile.dateOfBirth);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        children: [
          ProfileHeader(
            emoji: ProfileStatic.avatarEmoji,
            name: name,
            subtitle: email,
            onBack: () => Navigator.pop(context),
            onEdit: () => Navigator.pushNamed(context, AppRoutes.editProfile),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 22, 20, bottomInset + 24),
            child: ResponsiveContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionTitle(title: 'Personal Information'),
                  const SizedBox(height: 12),
                  AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        InfoRow(
                          label: 'Email',
                          value: email,
                          icon: LucideIcons.mail,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        const InfoRow(
                          label: 'Phone',
                          value: ProfileStatic.phone,
                          icon: LucideIcons.phone,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        InfoRow(
                          label: 'Age',
                          value: age != null ? '$age' : '—',
                          icon: LucideIcons.calendar,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        InfoRow(
                          label: 'Gender',
                          value: gender,
                          icon: LucideIcons.user,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        const InfoRow(
                          label: 'Blood Type',
                          value: ProfileStatic.bloodType,
                          icon: LucideIcons.droplet,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        const InfoRow(
                          label: 'Height',
                          value: ProfileStatic.height,
                          icon: LucideIcons.ruler,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        const InfoRow(
                          label: 'Weight',
                          value: ProfileStatic.weight,
                          icon: LucideIcons.scale,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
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
                  const Row(
                    children: [
                      Expanded(
                        child: SectionTitle(title: 'Wearable Device'),
                      ),
                      DemoBadge(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.wearableDevice),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: AppColors.tealLight,
                            borderRadius: AppRadii.smallRadius,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            device.emoji,
                            style: const TextStyle(fontSize: 24),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${device.name} · ${device.model}',
                                style: AppTypography.cardTitle.copyWith(
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: device.connected
                                          ? AppColors.success
                                          : AppColors.textLight,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    device.connected
                                        ? 'Connected'
                                        : 'Disconnected',
                                    style: AppTypography.caption,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          LucideIcons.chevronRight,
                          color: AppColors.textLight,
                          size: 20,
                        ),
                      ],
                    ),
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
