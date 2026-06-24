import 'package:flutter/material.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../data/vitals_mock.dart';
import '../widgets/vital_list_tile.dart';

/// Vitals tab root — lists every tracked vital sign.
class VitalsScreen extends StatelessWidget {
  const VitalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vitals = VitalsMock.all;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            GradientHeader(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Vital Signs',
                    style: AppTypography.h2.copyWith(color: AppColors.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Live from your Apple Watch',
                    style: AppTypography.body.copyWith(
                      color: AppColors.lavender,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: ResponsiveContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < vitals.length; i++) ...[
                      VitalListTile(
                        vital: vitals[i],
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.vitalDetail,
                          arguments: vitals[i].type,
                        ),
                      ),
                      if (i < vitals.length - 1) const SizedBox(height: 12),
                    ],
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
