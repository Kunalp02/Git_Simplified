import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Shared spacing and insets for every screen.
abstract final class AppLayout {
  static const double horizontal = 20;
  static const double gapXs = 8;
  static const double gapSm = 12;
  static const double gapMd = 16;
  static const double gapLg = 24;
  static const double cardRadius = 20;
  static const double navBarHeight = 68;
  static const double navBarMargin = 16;

  /// Scroll content padding so the last item clears the floating nav bar.
  static double scrollBottomPadding(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return navBarHeight + navBarMargin + safeBottom + gapMd;
  }

  static EdgeInsets screenPadding(BuildContext context) {
    return EdgeInsets.fromLTRB(
      horizontal,
      gapSm,
      horizontal,
      scrollBottomPadding(context),
    );
  }

  static EdgeInsets headerPadding(BuildContext context) {
    return EdgeInsets.fromLTRB(horizontal, gapSm, horizontal, 0);
  }
}

class ScreenHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const ScreenHeader({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
        ),
        const SizedBox(height: AppLayout.gapXs),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
      ],
    );
  }
}

class ScreenSection extends StatelessWidget {
  final String title;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const ScreenSection({
    super.key,
    required this.title,
    required this.child,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? EdgeInsets.fromLTRB(
        AppLayout.horizontal,
        AppLayout.gapLg,
        AppLayout.horizontal,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppLayout.gapSm),
          child,
        ],
      ),
    );
  }
}
