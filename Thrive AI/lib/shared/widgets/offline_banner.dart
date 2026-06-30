import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/network/connectivity_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// A slim app-level banner shown above all content while the device is offline.
/// Collapses to nothing when online.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ConnectivityService.instance,
      builder: (context, _) {
        if (!ConnectivityService.instance.isOffline) {
          return const SizedBox.shrink();
        }
        return Material(
          color: AppColors.navy,
          child: SafeArea(
            bottom: false,
            child: Semantics(
              liveRegion: true,
              label: "You're offline. Some features are unavailable.",
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      LucideIcons.wifiOff,
                      color: AppColors.mint,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "You're offline",
                      style: AppTypography.caption.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
