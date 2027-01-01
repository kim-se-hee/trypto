import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../theme/trypto_colors.dart';

enum _Tone { violet, yellow, teal, blue, pink }

const Map<String, _Tone> _knownTones = {
  'BTC': _Tone.yellow,
  'ETH': _Tone.violet,
  'XRP': _Tone.teal,
  'SOL': _Tone.pink,
  'USDT': _Tone.teal,
};

const List<_Tone> _letterTones = [
  _Tone.violet,
  _Tone.yellow,
  _Tone.teal,
  _Tone.blue,
];

/// 웹 `CoinIcon.tsx` 와 같은 식이어야 같은 코인이 웹과 앱에서 같은 색으로 보인다.
_Tone _toneOf(String symbol) =>
    _knownTones[symbol] ??
    _letterTones[symbol.codeUnits.fold(0, (sum, code) => sum + code) %
        _letterTones.length];

/// 코인 앞에 붙는 동그란 표시. 널리 알려진 코인은 기호로, 나머지는 첫 글자로 그린다.
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, required this.symbol, this.size = 30});

  final String symbol;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final (background, foreground, edge) = switch (_toneOf(symbol)) {
      _Tone.violet => (colors.brand, colors.onBrand, colors.brandEdge),
      _Tone.yellow => (
        colors.highlight,
        colors.onHighlight,
        colors.highlightEdge,
      ),
      _Tone.teal => (colors.primary, colors.onPrimary, colors.primaryEdge),
      _Tone.blue => (colors.coinBlue, colors.onCoinBlue, colors.coinBlueEdge),
      _Tone.pink => (colors.coinPink, colors.onCoinPink, colors.coinPinkEdge),
    };
    final hasGlyph = _GlyphPainter.symbols.contains(symbol);

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          shape: BoxShape.circle,
          border: Border.all(color: edge, width: size * 0.07),
        ),
        child: hasGlyph
            ? CustomPaint(
                size: Size.square(size * 0.62),
                painter: _GlyphPainter(symbol, foreground),
              )
            : Text(
                symbol.isEmpty ? '' : symbol.substring(0, 1),
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontFamily: TryptoFonts.display,
                  fontSize: size * 0.43,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: foreground,
                ),
              ),
      ),
    );
  }
}

/// 24×24 좌표로 그린 기호.
class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.symbol, this.color);

  static const symbols = {'BTC', 'ETH', 'XRP', 'SOL'};

  final String symbol;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);

    Paint line(double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (symbol) {
      case 'BTC':
        canvas
          ..translate(12, 12)
          ..rotate(12 * math.pi / 180)
          ..translate(-12, -12);
        final path = Path()
          ..moveTo(8.6, 5.6)
          ..lineTo(12.8, 5.6)
          ..arcToPoint(const Offset(12.8, 11.6), radius: const Radius.circular(3))
          ..lineTo(8.6, 11.6)
          ..close()
          ..moveTo(8.6, 11.6)
          ..lineTo(13.5, 11.6)
          ..arcToPoint(const Offset(13.5, 18), radius: const Radius.circular(3.2))
          ..lineTo(8.6, 18)
          ..close();
        for (final x in const [10.4, 13.0]) {
          path
            ..moveTo(x, 3.4)
            ..lineTo(x, 5.6)
            ..moveTo(x, 18)
            ..lineTo(x, 20.4);
        }
        for (final y in const [5.6, 18.0]) {
          path
            ..moveTo(6.8, y)
            ..lineTo(8.8, y);
        }
        canvas.drawPath(path, line(2));

      case 'ETH':
        canvas
          ..drawPath(
            Path()..addPolygon(const [
              Offset(12, 2.8),
              Offset(17.6, 12),
              Offset(12, 15.2),
              Offset(6.4, 12),
            ], true),
            Paint()..color = color,
          )
          ..drawPath(
            Path()..addPolygon(const [
              Offset(12, 17.2),
              Offset(17.4, 14),
              Offset(12, 21.4),
              Offset(6.6, 14),
            ], true),
            Paint()..color = color.withValues(alpha: color.a * 0.8),
          );

      case 'XRP':
        const bend = Radius.circular(3.8);
        canvas.drawPath(
          Path()
            ..moveTo(6, 5.5)
            ..lineTo(9.4, 8.8)
            ..arcToPoint(const Offset(14.6, 8.8), radius: bend, clockwise: false)
            ..lineTo(18, 5.5)
            ..moveTo(6, 18.5)
            ..lineTo(9.4, 15.2)
            ..arcToPoint(const Offset(14.6, 15.2), radius: bend)
            ..lineTo(18, 18.5),
          line(2.6),
        );

      case 'SOL':
        final bar = line(2.8);
        canvas
          ..drawLine(const Offset(8.4, 7.6), const Offset(18.4, 7.6), bar)
          ..drawLine(const Offset(5.6, 12), const Offset(15.6, 12), bar)
          ..drawLine(const Offset(8.4, 16.4), const Offset(18.4, 16.4), bar);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      oldDelegate.symbol != symbol || oldDelegate.color != color;
}
