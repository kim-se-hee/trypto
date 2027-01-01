import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../theme/trypto_colors.dart';

enum BottomMenuItem {
  market('마켓'),
  portfolio('포트폴리오'),
  wallet('입출금'),
  ranking('랭킹'),
  regret('투자 복기');

  const BottomMenuItem(this.label);

  final String label;
}

/// 하단 메뉴. 순서는 [BottomMenuItem] 의 선언 순서이고 라우터의 브랜치 순서와 같아야 한다.
class BottomMenu extends StatelessWidget {
  const BottomMenu({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        border: Border.all(color: colors.border),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TryptoRadius.xxl),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(
            children: [
              for (final item in BottomMenuItem.values)
                Expanded(
                  child: _MenuButton(
                    item: item,
                    selected: item.index == selectedIndex,
                    onTap: () => onSelected(item.index),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final BottomMenuItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final color = selected ? colors.link : colors.mutedForeground;

    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: TryptoMotion.colorTransition,
          height: 54,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: selected
                ? colors.accent
                : colors.accent.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CustomPaint(
                size: const Size.square(22),
                painter: _MenuIconPainter(item, color),
              ),
              const SizedBox(height: 2),
              // 글자 크기를 키운 기기에서도 다섯 칸이 한 줄에 남아야 한다.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 메뉴 그림. 웹(`components/layout/nav-items.tsx`)과 같은 24×24 좌표다.
class _MenuIconPainter extends CustomPainter {
  const _MenuIconPainter(this.item, this.color);

  final BottomMenuItem item;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final fill = Paint()..color = color;
    Paint line(double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    RRect box(double x, double y, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

    switch (item) {
      case BottomMenuItem.market:
        final wick = Path()
          ..moveTo(7, 4)
          ..lineTo(7, 7)
          ..moveTo(7, 16)
          ..lineTo(7, 20)
          ..moveTo(17, 4)
          ..lineTo(17, 9)
          ..moveTo(17, 17)
          ..lineTo(17, 20);
        canvas
          ..drawPath(wick, line(2.6))
          ..drawRRect(box(4, 7, 6, 9, 2.4), fill)
          ..drawRRect(box(14, 9, 6, 8, 2.4), fill);

      case BottomMenuItem.portfolio:
        final pie = Path()
          ..moveTo(11, 4.2)
          ..arcToPoint(
            const Offset(19.8, 13),
            radius: const Radius.circular(8.2),
            largeArc: true,
            clockwise: false,
          )
          ..lineTo(13, 13)
          ..arcToPoint(const Offset(11, 11), radius: const Radius.circular(2))
          ..close();
        final slice = Path()
          ..moveTo(14, 3.4)
          ..arcToPoint(
            const Offset(20.6, 10),
            radius: const Radius.circular(7.6),
          )
          ..lineTo(15, 10)
          ..arcToPoint(const Offset(14, 9), radius: const Radius.circular(1))
          ..close();
        canvas
          ..drawPath(pie, fill)
          ..drawPath(slice, fill);

      case BottomMenuItem.wallet:
        final arrows = Path()
          ..moveTo(5, 8.5)
          ..lineTo(17.5, 8.5)
          ..moveTo(14, 4.8)
          ..lineTo(18, 8.5)
          ..lineTo(14, 12.2)
          ..moveTo(19, 16)
          ..lineTo(6.5, 16)
          ..moveTo(10, 12.3)
          ..lineTo(6, 16)
          ..lineTo(10, 19.7);
        canvas.drawPath(arrows, line(2.6));

      case BottomMenuItem.ranking:
        final cup = Path()
          ..moveTo(7, 4)
          ..lineTo(17, 4)
          ..lineTo(17, 9)
          ..arcToPoint(const Offset(7, 9), radius: const Radius.circular(5))
          ..close();
        final handles = Path()
          ..moveTo(7, 6)
          ..lineTo(4.4, 6)
          ..cubicTo(4.4, 9, 5.4, 10.6, 7.6, 11)
          ..moveTo(17, 6)
          ..lineTo(19.6, 6)
          ..cubicTo(19.6, 9, 18.6, 10.6, 16.4, 11)
          ..moveTo(12, 14)
          ..lineTo(12, 17);
        canvas
          ..drawPath(cup, fill)
          ..drawPath(handles, line(2.2))
          ..drawRRect(box(7.5, 16.8, 9, 3.6, 1.6), fill);

      case BottomMenuItem.regret:
        final rewind = Path()
          ..moveTo(5, 5)
          ..lineTo(5, 10)
          ..lineTo(10, 10)
          ..moveTo(5.6, 10)
          ..arcToPoint(
            const Offset(4.8, 14),
            radius: const Radius.circular(7.4),
            largeArc: true,
          );
        final hands = Path()
          ..moveTo(12, 9)
          ..lineTo(12, 12.6)
          ..lineTo(14.4, 14.2);
        canvas
          ..drawPath(rewind, line(2.6))
          ..drawPath(hands, line(2.4));
    }
  }

  @override
  bool shouldRepaint(_MenuIconPainter oldDelegate) =>
      oldDelegate.item != item || oldDelegate.color != color;
}
