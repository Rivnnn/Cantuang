import 'package:flutter/material.dart';
import 'package:catat_uang/presentation/widgets/app_logo.dart';

export 'package:catat_uang/presentation/widgets/app_logo.dart';

/// Wrapper kompatibilitas untuk `CantuangLogo`
class CatatUangLogo extends StatelessWidget {
  final double size;
  final bool showDarkBackground;

  const CatatUangLogo({
    super.key,
    this.size = 56,
    this.showDarkBackground = false,
  });

  @override
  Widget build(BuildContext context) {
    return CantuangLogo(
      size: size,
      showDarkBackground: showDarkBackground,
    );
  }
}
