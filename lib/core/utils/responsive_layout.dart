import 'package:flutter/material.dart';

enum ScreenType {
  compact, // HP Portrait (< 600dp)
  medium, // Tablet / HP Landscape (600dp - 840dp)
  expanded, // Desktop / Tablet Layar Lebar (≥ 840dp)
}

class ResponsiveLayout {
  ResponsiveLayout._();

  static ScreenType getScreenType(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < 600) return ScreenType.compact;
    if (width < 840) return ScreenType.medium;
    return ScreenType.expanded;
  }

  static bool isCompact(BuildContext context) =>
      getScreenType(context) == ScreenType.compact;

  static bool isMedium(BuildContext context) =>
      getScreenType(context) == ScreenType.medium;

  static bool isExpanded(BuildContext context) =>
      getScreenType(context) == ScreenType.expanded;

  static bool isWide(BuildContext context) => !isCompact(context);

  static int getGridColumnCount(BuildContext context, {int base = 1}) {
    final screenType = getScreenType(context);
    switch (screenType) {
      case ScreenType.compact:
        return base;
      case ScreenType.medium:
        return base + 1;
      case ScreenType.expanded:
        return base + 2;
    }
  }
}

class ResponsiveBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, ScreenType screenType) builder;
  final Widget? compact;
  final Widget? medium;
  final Widget? expanded;

  const ResponsiveBuilder({
    super.key,
    required this.builder,
    this.compact,
    this.medium,
    this.expanded,
  });

  @override
  Widget build(BuildContext context) {
    final screenType = ResponsiveLayout.getScreenType(context);
    if (screenType == ScreenType.compact && compact != null) return compact!;
    if (screenType == ScreenType.medium && medium != null) return medium!;
    if (screenType == ScreenType.expanded && expanded != null) {
      return expanded!;
    }
    return builder(context, screenType);
  }
}
