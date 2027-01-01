import 'package:flutter/material.dart';

/// 아래쪽에 두께가 보이는 둥근 사각형. 버튼과 카드가 바닥에서 살짝 떠 있는 것처럼 보이게 한다.
///
/// 배경이 아니라 모양으로 그리므로 어떤 배경색과도 함께 쓸 수 있고, 눌림 효과도 가리지 않는다.
@immutable
class EdgeBorder extends OutlinedBorder {
  const EdgeBorder({
    required this.radius,
    required this.edgeColor,
    required this.edgeWidth,
    super.side,
  });

  final double radius;
  final Color edgeColor;
  final double edgeWidth;

  RRect _outer(Rect rect) =>
      RRect.fromRectAndRadius(rect, Radius.circular(radius)).scaleRadii();

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_outer(rect));

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_outer(rect).deflate(side.strokeInset));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final outer = _outer(rect);
    if (side.style != BorderStyle.none && side.width > 0) {
      canvas.drawRRect(outer.deflate(side.width / 2), side.toPaint());
    }
    if (edgeWidth <= 0) return;
    // 같은 모양을 위로 밀어 올렸을 때 남는 아래쪽 초승달이 두께다.
    final edge = Path.combine(
      PathOperation.difference,
      Path()..addRRect(outer),
      Path()..addRRect(outer.shift(Offset(0, -edgeWidth))),
    );
    canvas.drawPath(edge, Paint()..color = edgeColor);
  }

  @override
  EdgeBorder copyWith({BorderSide? side}) => EdgeBorder(
    radius: radius,
    edgeColor: edgeColor,
    edgeWidth: edgeWidth,
    side: side ?? this.side,
  );

  @override
  EdgeBorder scale(double t) => EdgeBorder(
    radius: radius * t,
    edgeColor: edgeColor,
    edgeWidth: edgeWidth * t,
    side: side.scale(t),
  );

  @override
  bool operator ==(Object other) =>
      other is EdgeBorder &&
      other.radius == radius &&
      other.edgeColor == edgeColor &&
      other.edgeWidth == edgeWidth &&
      other.side == side;

  @override
  int get hashCode => Object.hash(radius, edgeColor, edgeWidth, side);
}
