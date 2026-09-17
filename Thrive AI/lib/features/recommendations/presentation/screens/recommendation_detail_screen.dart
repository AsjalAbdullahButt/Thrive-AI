import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../data/recommendations_static.dart';
import '../widgets/rec_step_tile.dart';

/// Detail for a single [Recommendation], resolved by id from the route.
class RecommendationDetailScreen extends StatelessWidget {
  const RecommendationDetailScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final rec = RecommendationsStatic.byId(id);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            GradientHeader(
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
                          rec.category.toUpperCase(),
                          style: AppTypography.label.copyWith(
                            color: AppColors.mint,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Hero(
                    tag: 'rec-emoji-$id',
                    child: Text(
                      rec.emoji,
                      style: const TextStyle(fontSize: 40),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    rec.title,
                    style: AppTypography.h2.copyWith(color: AppColors.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    rec.subtitle,
                    style: AppTypography.body.copyWith(
                      color: AppColors.lavender,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
              child: ResponsiveContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionTitle(title: 'What to do'),
                    const SizedBox(height: 12),
                    AppCard(child: Text(rec.what, style: AppTypography.body)),
                    const SizedBox(height: 22),
                    const SectionTitle(title: 'Why it helps'),
                    const SizedBox(height: 12),
                    AppCard(child: Text(rec.why, style: AppTypography.body)),
                    const SizedBox(height: 22),
                    const SectionTitle(title: 'Steps'),
                    const SizedBox(height: 8),
                    AppCard(
                      child: Column(
                        children: [
                          for (var i = 0; i < rec.steps.length; i++)
                            RecStepTile(index: i + 1, text: rec.steps[i]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: rec.ctaLabel,
                      leadingIcon: LucideIcons.wind,
                      onPressed: () => Navigator.pushNamed(
                        context,
                        AppRoutes.breathingSession,
                      ),
                    ),
                    SizedBox(height: bottomInset + 24),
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
