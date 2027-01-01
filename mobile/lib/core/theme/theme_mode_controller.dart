import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 사용자가 고른 라이트·다크 보관소. 비밀 값은 아니지만 이 값 하나 때문에 저장소 패키지를
/// 더 들이지 않으려고 세션과 같은 저장소를 쓴다.
class ThemeModeStore {
  ThemeModeStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  static const String _key = 'theme_mode';

  final FlutterSecureStorage _storage;

  ThemeMode _mode = ThemeMode.system;

  ThemeMode get mode => _mode;

  /// runApp() 이전에 1회 호출한다. 첫 프레임부터 고른 모드로 그려야 화면이 번쩍이지 않는다.
  /// 읽기 실패는 '고른 적 없음' 으로 강등한다.
  Future<void> load() async {
    try {
      final saved = await _storage.read(key: _key);
      _mode = ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
    } catch (_) {
      _mode = ThemeMode.system;
    }
  }

  Future<void> save(ThemeMode mode) async {
    _mode = mode;
    try {
      await _storage.write(key: _key, value: mode.name);
    } catch (_) {
      // 저장하지 못해도 이번 실행 동안은 바뀐 채로 쓴다.
    }
  }
}

/// main() 에서 선적재한 인스턴스로 override 한다.
final themeModeStoreProvider = Provider<ThemeModeStore>(
  (ref) => ThemeModeStore(),
);

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

/// 고르기 전에는 기기 설정을 따르고, 한 번 바꾸면 그 선택을 기억한다.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(themeModeStoreProvider).mode;

  /// [current] 는 지금 화면에 보이는 밝기다. 기기 설정을 따르는 중에는 [state] 만으로 알 수 없다.
  Future<void> toggle(Brightness current) {
    state = current == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    return ref.read(themeModeStoreProvider).save(state);
  }
}
