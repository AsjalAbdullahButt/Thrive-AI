import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/async_loader.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../data/notifications_source.dart';
import '../../models/notification_item.dart';

/// Notifications list, reachable from the dashboard bell. Items are derived
/// client-side from live data (see [NotificationsSource]). Tapping an item
/// marks it read and opens its recommendation when actionable.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.load});

  /// Injectable loader (defaults to the live source); overridden in tests.
  final Future<List<NotificationItem>> Function()? load;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final Set<String> _read = {};

  void _onTap(NotificationItem item) {
    setState(() => _read.add(item.id));
    if (item.isActionable) {
      Navigator.pushNamed(
        context,
        AppRoutes.recommendationDetail,
        arguments: item.recommendationId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loader = widget.load ?? NotificationsSource.instance.load;
    return Scaffold(
      body: AsyncLoader<List<NotificationItem>>(
        load: loader,
        builder: (context, items) => _NotificationsBody(
          items: items,
          read: _read,
          onTap: _onTap,
        ),
      ),
    );
  }
}

class _NotificationsBody extends StatelessWidget {
  const _NotificationsBody({
    required this.items,
    required this.read,
    required this.onTap,
  });

  final List<NotificationItem> items;
  final Set<String> read;
  final void Function(NotificationItem) onTap;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
          children: [
            GradientHeader(
              child: Row(
                children: [
                  GradientHeader.iconButton(
                    icon: LucideIcons.chevronLeft,
                    onTap: () => Navigator.pop(context),
                    label: 'Back',
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Notifications',
                      style: AppTypography.title.copyWith(
                        color: AppColors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 24),
              child: ResponsiveContent(
                child: items.isEmpty
                    ? const _EmptyState()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < items.length; i++) ...[
                            _NotificationTile(
                              item: items[i],
                              read: read.contains(items[i].id),
                              onTap: () => onTap(items[i]),
                            ),
                            if (i < items.length - 1)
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

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.item,
    required this.read,
    required this.onTap,
  });

  final NotificationItem item;
  final bool read;
  final VoidCallback onTap;

  (IconData, Color) get _visual => switch (item.kind) {
    NotificationKind.insight => (LucideIcons.alertTriangle, AppColors.warning),
    NotificationKind.reminder => (LucideIcons.pill, AppColors.teal),
    NotificationKind.sync => (LucideIcons.refreshCw, AppColors.slate),
    NotificationKind.achievement => (LucideIcons.award, AppColors.success),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _visual;
    return Opacity(
      opacity: read ? 0.6 : 1,
      child: AppCard(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: AppRadii.smallRadius,
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: AppTypography.cardTitle.copyWith(fontSize: 14),
                        ),
                      ),
                      if (!read)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.teal,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(item.message, style: AppTypography.bodySmall),
                  const SizedBox(height: 8),
                  Text(item.time, style: AppTypography.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.tealLight,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              LucideIcons.bellOff,
              color: AppColors.tealDark,
              size: 30,
            ),
          ),
          const SizedBox(height: 16),
          Text("You're all caught up", style: AppTypography.title),
          const SizedBox(height: 6),
          Text(
            'No new notifications right now.',
            style: AppTypography.body,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
