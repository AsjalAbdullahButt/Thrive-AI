import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../models/medical_event.dart';

/// Full detail for a single [MedicalEvent], passed via the route.
class MedicalEventDetailScreen extends StatelessWidget {
  const MedicalEventDetailScreen({super.key, required this.event});

  final MedicalEvent event;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            GradientHeader(
              gradient: AppGradients.tealNavyHeader,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GradientHeader.iconButton(
                        icon: LucideIcons.chevronLeft,
                        onTap: () => Navigator.pop(context),
                        label: 'Back',
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(50),
                        ),
                        child: Text(
                          event.category.label.toUpperCase(),
                          style: AppTypography.label.copyWith(
                            color: AppColors.mint,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Hero(
                    tag: 'medical-emoji-${event.id}',
                    child: Text(
                      event.emoji,
                      style: const TextStyle(fontSize: 40),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    event.title,
                    style: AppTypography.h2.copyWith(color: AppColors.white),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${event.date}  ·  ${event.provider}',
                    style: AppTypography.body.copyWith(
                      color: AppColors.lavender,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 22, 20, bottomInset + 24),
              child: ResponsiveContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionTitle(title: 'Summary'),
                    const SizedBox(height: 12),
                    AppCard(
                      child: Text(event.summary, style: AppTypography.body),
                    ),
                    const SizedBox(height: 22),
                    const SectionTitle(title: 'Details'),
                    const SizedBox(height: 12),
                    AppCard(
                      child: Text(event.details, style: AppTypography.body),
                    ),
                    const SizedBox(height: 22),
                    const SectionTitle(title: 'Tags'),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final tag in event.tags)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: event.category.color.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(50),
                            ),
                            child: Text(
                              tag,
                              style: AppTypography.caption.copyWith(
                                color: event.category.color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    AppCard(
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: AppColors.tealLight,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              LucideIcons.stethoscope,
                              color: AppColors.tealDark,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Provider', style: AppTypography.caption),
                                const SizedBox(height: 2),
                                Text(
                                  event.provider,
                                  style: AppTypography.cardTitle.copyWith(
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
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
