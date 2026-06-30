import 'package:flutter/material.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import 'error_retry.dart';

/// Drives the `loading -> (data | error)` flow for a single async fetch and
/// adds pull-to-refresh. The [builder] renders the data state (it decides
/// whether the payload is "empty" and shows an [EmptyState] itself) and should
/// return a scrollable so RefreshIndicator works; the loading and error states
/// are made scrollable automatically.
class AsyncLoader<T> extends StatefulWidget {
  const AsyncLoader({
    super.key,
    required this.load,
    required this.builder,
    this.loadingBuilder,
    this.enableRefresh = true,
  });

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;
  final WidgetBuilder? loadingBuilder;
  final bool enableRefresh;

  @override
  State<AsyncLoader<T>> createState() => _AsyncLoaderState<T>();
}

class _AsyncLoaderState<T> extends State<AsyncLoader<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  Future<void> _reload() async {
    final next = widget.load();
    setState(() => _future = next);
    // Let RefreshIndicator await completion; FutureBuilder renders any error.
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final body = FutureBuilder<T>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return _ScrollableCenter(
            child: widget.loadingBuilder?.call(context) ?? const _Spinner(),
          );
        }
        if (snap.hasError) {
          final e = snap.error;
          final message = e is ApiException
              ? e.message
              : 'Something went wrong. Please try again.';
          return _ScrollableCenter(
            child: ErrorRetry(message: message, onRetry: _reload),
          );
        }
        return widget.builder(context, snap.data as T);
      },
    );

    if (!widget.enableRefresh) return body;
    return RefreshIndicator(
      onRefresh: _reload,
      color: AppColors.teal,
      child: body,
    );
  }
}

/// Centers [child] inside an always-scrollable viewport so it can sit under a
/// RefreshIndicator (loading/error states are pull-to-refreshable too).
class _ScrollableCenter extends StatelessWidget {
  const _ScrollableCenter({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(48),
      child: SizedBox(
        width: 38,
        height: 38,
        child: CircularProgressIndicator(
          strokeWidth: 3,
          valueColor: AlwaysStoppedAnimation<Color>(AppColors.teal),
        ),
      ),
    );
  }
}
