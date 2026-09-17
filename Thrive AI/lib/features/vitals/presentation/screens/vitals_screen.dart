import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/vital_sign.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/async_loader.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/skeleton_loader.dart';
import '../../data/vitals_mock.dart';
// LIVE: replaced vitals_mock as the data source with VitalsRepository.
import '../../data/vitals_repository.dart';
import '../widgets/vital_list_tile.dart';

/// Vitals tab root — lists tracked vital signs from the latest live reading
/// (HR/HRV), with loading / empty / error states and pull-to-refresh.
class VitalsScreen extends StatelessWidget {
  const VitalsScreen({super.key, this.load});

  /// Injectable loader (defaults to the live repository); overridden in tests.
  final Future<LatestVitals> Function()? load;

  @override
  Widget build(BuildContext context) {
    final loader = load ?? VitalsRepository.instance.latest;
    return Scaffold(
      body: AsyncLoader<LatestVitals>(
        load: loader,
        loadingBuilder: (context) => const _VitalsSkeleton(),
        builder: (context, latest) => _VitalsContent(latest: latest),
      ),
    );
  }
}

/// Shown while [LatestVitals] loads: header title + three list-row shapes
/// matching [VitalListTile], instead of a spinner.
class _VitalsSkeleton extends StatelessWidget {
  const _VitalsSkeleton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          const GradientHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLoader.onDark(width: 140, height: 20),
                SizedBox(height: 8),
                SkeletonLoader.onDark(width: 200, height: 13),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: ResponsiveContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    _rowSkeleton(),
                    if (i < 2) const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowSkeleton() {
    return const AppCard(
      padding: EdgeInsets.all(14),
      child: Row(
        children: [
          SkeletonLoader(width: 48, height: 48, borderRadius: AppRadii.smallRadius),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLoader(width: 90, height: 14),
                SizedBox(height: 8),
                SkeletonLoader(width: 60, height: 10),
              ],
            ),
          ),
          SkeletonLoader(width: 40, height: 20),
        ],
      ),
    );
  }
}

class _VitalsContent extends StatelessWidget {
  const _VitalsContent({required this.latest});

  final LatestVitals latest;

  /// Inject live HR/HRV values into the tiles (isDemo:false marks them live);
  /// Sleep has no backend source, so it stays demo (isDemo defaults true).
  List<VitalSign> _vitals() => [
    latest.hrValue != null
        ? VitalsMock.heartRate.copyWith(value: latest.hrValue!, isDemo: false)
        : VitalsMock.heartRate,
    VitalsMock.sleep,
    latest.hrvRmssd != null
        ? VitalsMock.hrv.copyWith(value: latest.hrvRmssd!, isDemo: false)
        : VitalsMock.hrv,
  ];

  @override
  Widget build(BuildContext context) {
    final vitals = _vitals();
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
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
                  'Live from your connected device',
                  style: AppTypography.body.copyWith(color: AppColors.lavender),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: ResponsiveContent(
              child: latest.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.only(top: 32),
                      child: EmptyState(
                        icon: LucideIcons.heartPulse,
                        title: 'No readings yet',
                        message:
                            'Connect your device and start a session to see '
                            'your live vital signs here.',
                      ),
                    )
                  : Column(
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
                          if (i < vitals.length - 1)
                            const SizedBox(height: 12),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
