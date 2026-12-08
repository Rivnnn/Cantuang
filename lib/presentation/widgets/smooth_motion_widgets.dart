import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:catat_uang/core/theme/app_theme.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';

/// Animasi masuk bertahap (staggered fade + subtle upward slide)
/// dengan kurva halus tanpa terasa kaku.
class SmoothEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration duration;

  const SmoothEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 420),
  });

  @override
  State<SmoothEntrance> createState() => _SmoothEntranceState();
}

class _SmoothEntranceState extends State<SmoothEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = curved;
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.045),
      end: Offset.zero,
    ).animate(curved);

    final delayMs = (widget.index * 55).clamp(0, 350);
    Future.delayed(Duration(milliseconds: delayMs), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _offset,
        child: widget.child,
      ),
    );
  }
}

/// Pembungkus sentuhan taktil yang mengecil halus saat ditekan.
class TactileScaleButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const TactileScaleButton({
    super.key,
    required this.child,
    this.onTap,
  });

  @override
  State<TactileScaleButton> createState() => _TactileScaleButtonState();
}

class _TactileScaleButtonState extends State<TactileScaleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Angka Rupiah yang beranimasi halus setiap kali nominal berubah.
class AnimatedRupeeText extends StatelessWidget {
  final int amount;
  final TextStyle? style;
  final String prefix;

  const AnimatedRupeeText({
    super.key,
    required this.amount,
    this.style,
    this.prefix = '',
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: amount.toDouble()),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutQuart,
      builder: (context, value, _) {
        return Text(
          '$prefix${RupiahFormatter.format(value.round())}',
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

/// Progress bar spektrum warna pelangi dengan badge persentase hitam mengambang.
class SpectrumProgressBar extends StatelessWidget {
  final double progress; // 0.0 .. 1.0
  final bool showDarkBadge;

  const SpectrumProgressBar({
    super.key,
    required this.progress,
    this.showDarkBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final pct = (clamped * 100).round();

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: clamped),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, animVal, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final indicatorX = (width * animVal).clamp(18.0, width - 18.0);

            return SizedBox(
              height: showDarkBadge ? 34 : 12,
              child: Stack(
                alignment: Alignment.bottomLeft,
                children: [
                  // Track abu-abu
                  Container(
                    height: 9,
                    width: width,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE9EDF3),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  // Fill spektrum
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: animVal,
                      child: Container(
                        height: 9,
                        width: width,
                        decoration: const BoxDecoration(
                          gradient: AppColors.spectrumGradient,
                        ),
                      ),
                    ),
                  ),
                  if (showDarkBadge)
                    Positioned(
                      left: indicatorX - 18,
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.darkNavPill,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          '$pct%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Busur setengah lingkaran spektrum seperti pada layar Target Tabungan referensi.
class SemiCircleGoalGauge extends StatelessWidget {
  final double progress; // 0.0 .. 1.0
  final String centerSubtitle;
  final String centerValue;

  const SemiCircleGoalGauge({
    super.key,
    required this.progress,
    required this.centerSubtitle,
    required this.centerValue,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: clamped),
      duration: const Duration(milliseconds: 780),
      curve: Curves.easeOutQuart,
      builder: (context, value, _) {
        return SizedBox(
          height: 145,
          width: double.infinity,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              CustomPaint(
                size: const Size(240, 130),
                painter: _SemiCircleGaugePainter(progress: value),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      centerSubtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      centerValue,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SemiCircleGaugePainter extends CustomPainter {
  final double progress;

  const _SemiCircleGaugePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 10);
    final radius = math.min(size.width / 2 - 16, size.height - 20);
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Track latar belakang
    final trackPaint = Paint()
      ..color = const Color(0xFFE9EDF3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, math.pi, math.pi, false, trackPaint);

    if (progress > 0.005) {
      final activePaint = Paint()
        ..shader = const SweepGradient(
          startAngle: math.pi,
          endAngle: math.pi * 2,
          colors: AppColors.spectrumColors,
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(rect, math.pi, math.pi * progress, false, activePaint);
    }

    // Penunjuk jarum segitiga kecil di titik progres
    final angle = math.pi + (math.pi * progress);
    final innerR = radius - 14;
    final tip = Offset(
      center.dx + innerR * math.cos(angle),
      center.dy + innerR * math.sin(angle),
    );
    final pointerPaint = Paint()
      ..color = AppColors.darkNavPill
      ..style = PaintingStyle.fill;
    canvas.drawCircle(tip, 4.5, pointerPaint);
  }

  @override
  bool shouldRepaint(covariant _SemiCircleGaugePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}