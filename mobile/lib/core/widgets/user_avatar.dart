import 'package:flutter/material.dart';

/// 프로필 그림. 무늬 날개를 단 종이비행기다. 라이트·다크에서 같은 색을 쓴다.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, this.userId, this.size = 34});

  /// 다른 사람의 그림을 그릴 때 준다. 비우면 내 그림이다.
  final int? userId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final userId = this.userId;
    return CustomPaint(
      size: Size.square(size),
      painter: _AvatarPainter(
        userId == null ? _myPlane : _planes[userId % _planes.length],
      ),
    );
  }
}

class _Plane {
  const _Plane({
    required this.sky,
    required this.wing,
    required this.fold,
    required this.ink,
    this.dotted = false,
  });

  final Color sky;
  final Color wing;
  final Color fold;

  /// 날개 무늬의 색.
  final Color ink;

  /// 참이면 물방울, 거짓이면 줄무늬다.
  final bool dotted;
}

const _myPlane = _Plane(
  sky: Color(0xFF2BCBD2),
  wing: Color(0xFFFFFFFF),
  fold: Color(0xFFBDEDEF),
  ink: Color(0xFFFFCB38),
);

/// 웹 `UserAvatar.tsx` 와 순서까지 같아야 같은 사람이 웹과 앱에서 같은 그림으로 보인다.
const _planes = [
  _Plane(
    sky: Color(0xFFFFCB38),
    wing: Color(0xFF7A4BE0),
    fold: Color(0xFF5930B4),
    ink: Color(0xFFFFFFFF),
    dotted: true,
  ),
  _Plane(
    sky: Color(0xFF7A4BE0),
    wing: Color(0xFFFFFFFF),
    fold: Color(0xFFD5C4FB),
    ink: Color(0xFF2BCBD2),
    dotted: true,
  ),
  _Plane(
    sky: Color(0xFFD5C4FB),
    wing: Color(0xFF7A4BE0),
    fold: Color(0xFF5930B4),
    ink: Color(0xFFFFCB38),
  ),
  _Plane(
    sky: Color(0xFFBFF0F1),
    wing: Color(0xFF129CA3),
    fold: Color(0xFF0B7077),
    ink: Color(0xFFDCF8F8),
  ),
  _Plane(
    sky: Color(0xFFFFE7A3),
    wing: Color(0xFF2BCBD2),
    fold: Color(0xFF129CA3),
    ink: Color(0xFFFFFFFF),
    dotted: true,
  ),
  _Plane(
    sky: Color(0xFFFFD1E3),
    wing: Color(0xFFFFFFFF),
    fold: Color(0xFFF3A9C7),
    ink: Color(0xFF7A4BE0),
  ),
];

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter(this.plane);

  final _Plane plane;

  static const _nose = Offset(98, 30);
  static const _tail = Offset(14, 59);
  static const _center = Offset(51, 64);
  static const _bottom = Offset(58, 94);
  static const _dots = [
    Offset(32, 56),
    Offset(49, 55),
    Offset(66, 51),
    Offset(57, 42),
    Offset(74, 40),
    Offset(83, 34),
    Offset(40, 62),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    canvas.drawCircle(const Offset(60, 60), 60, Paint()..color = plane.sky);

    _drawWing(canvas, const [_nose, _center, _bottom], plane.fold);
    const wing = [_nose, _tail, _center];
    _drawWing(canvas, wing, plane.wing);

    final ink = Paint()
      ..color = plane.ink
      ..strokeWidth = 7;
    canvas
      ..save()
      ..clipPath(Path()..addPolygon(wing, true));
    if (plane.dotted) {
      for (final dot in _dots) {
        canvas.drawCircle(dot, 5, ink);
      }
    } else {
      for (final x in const [42.0, 62.0, 82.0]) {
        canvas.drawLine(Offset(x, 20), Offset(x - 22, 80), ink);
      }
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
  bool shouldRepaint(_AvatarPainter oldDelegate) => oldDelegate.plane != plane;
}
