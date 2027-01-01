import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/theme.dart';
import '../theme/theme_mode_controller.dart';
import '../theme/trypto_colors.dart';

/// 라이트·다크 전환 스위치. 보이는 크기는 64×34 지만 누르는 칸은 높이 44 다.
class ThemeToggle extends ConsumerWidget {
  const ThemeToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.tryptoColors;
    final isDark = colors.brightness == Brightness.dark;

    return Semantics(
      button: true,
      label: isDark ? '라이트 모드로 바꾸기' : '다크 모드로 바꾸기',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () =>
            ref.read(themeModeProvider.notifier).toggle(colors.brightness),
        child: SizedBox(
          width: 64,
          height: 44,
          child: Center(
            child: Container(
              width: 64,
              height: 34,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: isDark ? colors.muted : colors.primarySoft,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: colors.input),
              ),
              child: AnimatedAlign(
                duration: TryptoMotion.colorTransition,
                alignment: isDark
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark ? colors.brand : colors.highlight,
                  ),
                  child: CustomPaint(
                    painter: isDark
                        ? _MoonPainter(colors.onBrand)
                        : _SunPainter(colors.onHighlight),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 24×24 좌표로 그린 그림을 26 원 안에 16 크기로 앉힌다.
void _toIconBox(Canvas canvas, Size size) {
  const scale = 16 / 24;
  canvas
    ..translate((size.width - 16) / 2, (size.height - 16) / 2)
    ..scale(scale);
}

class _SunPainter extends CustomPainter {
  const _SunPainter(this.color);

  final Color color;

  static const _rays = [
    (Offset(12, 2.6), Offset(12, 4.8)),
    (Offset(12, 19.2), Offset(12, 21.4)),
    (Offset(2.6, 12), Offset(4.8, 12)),
    (Offset(19.2, 12), Offset(21.4, 12)),
    (Offset(5.4, 5.4), Offset(6.9, 6.9)),
    (Offset(17.1, 17.1), Offset(18.6, 18.6)),
    (Offset(18.6, 5.4), Offset(17.1, 6.9)),
    (Offset(6.9, 17.1), Offset(5.4, 18.6)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    _toIconBox(canvas, size);
    canvas.drawCircle(const Offset(12, 12), 4.6, Paint()..color = color);
    final ray = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (final (from, to) in _rays) {
      canvas.drawLine(from, to, ray);
    }
  }

  @override
  bool shouldRepaint(_SunPainter oldDelegate) => oldDelegate.color != color;
}

class _MoonPainter extends CustomPainter {
  const _MoonPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    _toIconBox(canvas, size);
    const radius = Radius.circular(8.4);
    final moon = Path()
      ..moveTo(20, 14.6)
      ..arcToPoint(const Offset(9.4, 4), radius: radius)
      ..arcToPoint(
        const Offset(20, 14.6),
        radius: radius,
        largeArc: true,
        clockwise: false,
      )
      ..close();
    canvas.drawPath(moon, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MoonPainter oldDelegate) => oldDelegate.color != color;
}
