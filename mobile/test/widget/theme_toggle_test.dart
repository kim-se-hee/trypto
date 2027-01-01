import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trypto/core/theme/theme.dart';
import 'package:trypto/core/theme/theme_mode_controller.dart';
import 'package:trypto/core/theme/trypto_colors.dart';
import 'package:trypto/core/widgets/theme_toggle.dart';

/// 고르기 전에는 기기 설정을 따르고, 한 번 바꾸면 앱을 다시 켜도 그 선택이 남아야 한다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> pumpToggle(WidgetTester tester, ThemeModeStore store) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [themeModeStoreProvider.overrideWithValue(store)],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            themeMode: ref.watch(themeModeProvider),
            theme: buildTryptoTheme(),
            darkTheme: buildTryptoTheme(Brightness.dark),
            themeAnimationDuration: Duration.zero,
            home: const Scaffold(body: Center(child: ThemeToggle())),
          ),
        ),
      ),
    );
  }

  Brightness shown(WidgetTester tester) =>
      tester.element(find.byType(ThemeToggle)).tryptoColors.brightness;

  testWidgets('고르기 전에는 기기 설정을 따른다', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await pumpToggle(tester, ThemeModeStore());

    expect(shown(tester), Brightness.dark);
  });

  testWidgets('기기가 다크일 때 누르면 라이트로 바뀐다', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpToggle(tester, ThemeModeStore());

    await tester.tap(find.byType(ThemeToggle));
    await tester.pumpAndSettle();

    expect(shown(tester), Brightness.light);
  });

  testWidgets('바꾼 모드는 앱을 다시 켜도 남는다', (tester) async {
    await pumpToggle(tester, ThemeModeStore());
    await tester.tap(find.byType(ThemeToggle));
    await tester.pumpAndSettle();
    expect(shown(tester), Brightness.dark);

    final restarted = ThemeModeStore();
    await restarted.load();

    expect(restarted.mode, ThemeMode.dark);
  });
}
