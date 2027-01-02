import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trypto/core/theme/theme.dart';
import 'package:trypto/core/theme/trypto_colors.dart';
import 'package:trypto/core/widgets/profit_badge.dart';

void main() {
  Future<(TryptoBadge, TryptoColors)> pump(
    WidgetTester tester,
    double rate,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTryptoTheme(),
        home: Center(child: ProfitBadge(rate: rate)),
      ),
    );
    final finder = find.byType(TryptoBadge);
    return (
      tester.widget<TryptoBadge>(finder),
      tester.element(finder).tryptoColors,
    );
  }

  testWidgets('오르면 초록, 내리면 빨강이다', (tester) async {
    final (up, colors) = await pump(tester, 0.0234);
    expect(up.label, '+2.34%');
    expect(up.foreground, colors.positive);

    final (down, _) = await pump(tester, -0.0108);
    expect(down.label, '\u22121.08%');
    expect(down.foreground, colors.negative);
  });

  testWidgets('조금 오르내려 0.00% 로 적히면 회색이다', (tester) async {
    for (final rate in [0.0, 0.00001, -0.00001]) {
      final (badge, colors) = await pump(tester, rate);
      expect(badge.label, '0.00%');
      expect(badge.foreground, colors.mutedForeground);
      expect(badge.background, colors.muted);
    }
  });
}
