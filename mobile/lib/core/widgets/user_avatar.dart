import 'package:flutter/material.dart';

/// 프로필 그림. 줄무늬 날개를 단 종이비행기다. 라이트·다크에서 같은 색을 쓴다.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _AvatarPainter());
}

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter();

  static const _sky = Color(0xFF2BCBD2);
  static const _fold = Color(0xFFBDEDEF);
  static const _stripe = Color(0xFFFFCB38);

  static const _nose = Offset(98, 30);
  static const _tail = Offset(14, 59);
  static const _center = Offset(51, 64);
  static const _bottom = Offset(58, 94);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    canvas.drawCircle(const Offset(60, 60), 60, Paint()..color = _sky);

    _drawWing(canvas, const [_nose, _center, _bottom], _fold);
    const wing = [_nose, _tail, _center];
    _drawWing(canvas, wing, Colors.white);

    final stripe = Paint()
      ..color = _stripe
      ..strokeWidth = 7;
    canvas
      ..save()
      ..clipPath(Path()..addPolygon(wing, true));
    for (final x in const [42.0, 62.0, 82.0]) {
      canvas.drawLine(Offset(x, 20), Offset(x - 22, 80), stripe);
    }
    canvas.restore();
  }

  /// 선을 덧그려 모서리를 둥글린다.
  void _drawWing(Canvas canvas, List<Offset> points, Color color) {
    final path = Path()..addPolygon(points, true);
    final paint = Paint()..color = color;
    canvas.drawPath(path, paint);
    canvas.drawPath(
      path,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_AvatarPainter oldDelegate) => false;
}
