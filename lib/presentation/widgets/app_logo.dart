import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:catat_uang/core/theme/app_theme.dart';

enum CantuangLogoType {
  vector,
  asset,
}

/// Widget Logo Modular **cantuang**
/// Dapat disesuaikan ukurannya, warnanya, atau diganti dengan file aset gambar sendiri.
class CantuangLogo extends StatelessWidget {
  final double size;
  final bool showDarkBackground;
  final CantuangLogoType logoType;
  final String? customAssetPath;
  final Color? primaryColor;

  const CantuangLogo({
    super.key,
    this.size = 56,
    this.showDarkBackground = false,
    this.logoType = CantuangLogoType.vector,
    this.customAssetPath,
    this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    if (logoType == CantuangLogoType.asset && customAssetPath != null) {
      return Image.asset(
        customAssetPath!,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => _buildVectorLogo(),
      );
    }
    return _buildVectorLogo();
  }

  Widget _buildVectorLogo() {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CantuangLogoPainter(
          showDarkBackground: showDarkBackground,
          customPrimaryColor: primaryColor,
        ),
      ),
    );
  }
}

class _CantuangLogoPainter extends CustomPainter {
  final bool showDarkBackground;
  final Color? customPrimaryColor;

  const _CantuangLogoPainter({
    required this.showDarkBackground,
    this.customPrimaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // 1. Lingkaran dasar
    final bgPaint = Paint()
      ..color = showDarkBackground ? AppColors.slateTealDark : Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, bgPaint);

    // 2. Cincin busur gradien spektrum di tepi dalam
    final arcRect = Rect.fromCircle(center: center, radius: radius * 0.76);
    final spectrumPaint = Paint()
      ..shader = const SweepGradient(
        startAngle: -math.pi * 0.75,
        endAngle: math.pi * 1.25,
        colors: <Color>[
          Color(0xFF38BDF8),
          Color(0xFF60A5FA),
          Color(0xFFFBBF24),
          Color(0xFFFB7185),
          Color(0xFFF06292),
        ],
      ).createShader(arcRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.11
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      arcRect,
      -math.pi * 0.85,
      math.pi * 1.55,
      false,
      spectrumPaint,
    );

    // 3. Monogram huruf 'c' / pita lipat dompet geometris di tengah
    final innerColor = customPrimaryColor ??
        (showDarkBackground ? Colors.white : AppColors.slateTeal);
    final markPaint = Paint()
      ..color = innerColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(center.dx + radius * 0.22, center.dy - radius * 0.22)
      ..cubicTo(
        center.dx - radius * 0.35,
        center.dy - radius * 0.35,
        center.dx - radius * 0.35,
        center.dy + radius * 0.35,
        center.dx + radius * 0.22,
        center.dy + radius * 0.22,
      );
    canvas.drawPath(path, markPaint);

    // 4. Titik aksen emas khas cantuang di dalam busur 'c'
    final dotPaint = Paint()
      ..color = const Color(0xFFFFB300)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(center.dx + radius * 0.08, center.dy),
      size.width * 0.075,
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CantuangLogoPainter oldDelegate) {
    return oldDelegate.showDarkBackground != showDarkBackground ||
        oldDelegate.customPrimaryColor != customPrimaryColor;
  }
}
