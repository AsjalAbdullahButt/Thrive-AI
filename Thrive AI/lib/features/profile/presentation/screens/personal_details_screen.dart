import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../data/profile_mock.dart';
import '../widgets/info_row.dart';
import '../widgets/profile_header.dart';
import '../widgets/wellness_ring.dart';

/// Read-only personal details with links to edit and the wearable device.
class PersonalDetailsScreen extends StatelessWidget {
  const PersonalDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = ProfileMock.user;
    final device = ProfileMock.device;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            ProfileHeader(
              emoji: user.emoji,
              name: user.name,
              subtitle: user.patientId,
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
                            value: user.email,
                            icon: LucideIcons.mail,
                          ),
                          const Divider(height: 1, color: AppColors.border),
                          InfoRow(
                            label: 'Phone',
                            value: user.phone,
                            icon: LucideIcons.phone,
                          ),
                          const Divider(height: 1, color: AppColors.border),
                          InfoRow(
                            label: 'Age',
                            value: '${user.age}',
                            icon: LucideIcons.calendar,
                          ),
                          const Divider(height: 1, color: AppColors.border),
                          InfoRow(
                            label: 'Gender',
                            value: user.gender,
                            icon: LucideIcons.user,
                          ),
                          const Divider(height: 1, color: AppColors.border),
                          InfoRow(
                            label: 'Blood Type',
                            value: user.bloodType,
                            icon: LucideIcons.droplet,
                          ),
                          const Divider(height: 1, color: AppColors.border),
                          InfoRow(
                            label: 'Height',
                            value: user.height,
                            icon: LucideIcons.ruler,
                          ),
                          const Divider(height: 1, color: AppColors.border),
                          InfoRow(
                            label: 'Weight',
                            value: user.weight,
                            icon: LucideIcons.scale,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const SectionTitle(title: 'Wellness Overview'),
                    const SizedBox(height: 12),
                    AppCard(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          for (final ring in ProfileMock.rings)
                            WellnessRing(
                              label: ring.label,
                              value: ring.value,
                              color: ring.color,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const SectionTitle(title: 'Wearable Device'),
                    const SizedBox(height: 12),
                    AppCard(
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.wearableDevice,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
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
      ),
    );
  }
}
