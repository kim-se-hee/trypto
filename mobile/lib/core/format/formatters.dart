import 'package:intl/intl.dart';

import '../json/decimal_x.dart';

/// 웹 `frontend/src/lib/formatters.ts` 의 이식본(사양서 §8.5). 모든 화면은 이 파일의 함수만 쓴다.
///
/// 로케일을 `en_US` 로 못 박는다. 여기 쓰는 패턴은 전부 숫자와 구분자뿐이라 ko-KR 과 출력이
/// 같고(§8.5.0), 로케일 데이터를 초기화하지 않아도 어디서나 같은 결과가 나온다.
const String _locale = 'en_US';

/// `NumberFormat` 생성자는 패턴 문자열을 파싱한다. 함수 안에서 만들면 티커 갱신마다
/// 프레임당 수백 µs 를 그냥 버린다(계획서 §4.2.5-9). 최상위에 한 번만 만든다.
final NumberFormat _grp = NumberFormat('#,##0.###', _locale); // 소수 0~3 (기본)
// 거래소처럼 싼 코인일수록 소수를 더 길게 적는다. 16.0 · 5.90 · 0.524
final NumberFormat _f1to3 = NumberFormat('#,##0.0##', _locale);
final NumberFormat _f2to3 = NumberFormat('#,##0.00#', _locale);
final NumberFormat _f3to8 = NumberFormat('#,##0.000#####', _locale);
final NumberFormat _upto8 = NumberFormat('#,##0.########', _locale);
final NumberFormat _int0 = NumberFormat('#,##0', _locale); // 소수 0
final NumberFormat _upto2 = NumberFormat('#,##0.##', _locale); // 소수 0~2
final NumberFormat _fix2 = NumberFormat('#,##0.00', _locale); // 소수 정확히 2
final NumberFormat _fix4 = NumberFormat('#,##0.0000', _locale); // 소수 정확히 4
final NumberFormat _f2to4 = NumberFormat('#,##0.00##', _locale); // 소수 2~4
final NumberFormat _f4to8 = NumberFormat('#,##0.0000####', _locale); // 소수 4~8

const double _man = 10000;

/// JS `Math.round` 는 0.5 를 항상 +∞ 방향으로 올리고 Dart `round()` 는 0 에서 먼 쪽으로 올린다.
/// 음수 절반값(-12.5)에서 갈리므로 웹 쪽 규칙을 그대로 재현한다.
int _jsRound(double value) => (value + 0.5).floor();

/// 원화 약어, 단위 포함. 만원 미만을 반올림하므로 잔고·자산 표시에는 쓰지 않는다 —
/// 라운드 설정값·안내 문구 전용이다. §8.5.1
String formatKRW(double value) {
  final abs = value.abs();
  final sign = value < 0 ? '-' : '';
  if (abs < _man) return '$sign${_int0.format(abs.round())}원';
  final man = (abs / _man).round();
  final eok = man ~/ 10000;
  final rest = man % 10000;
  if (eok == 0) return '$sign${_int0.format(man)}만원';
  if (rest > 0) return '$sign$eok억 ${_int0.format(rest)}만원';
  return '$sign$eok억원';
}

/// 원화 약어, 단위 없음. §8.5.2
///
/// 1만 미만에서만 [formatKRW] 와 갈린다 — 부호 있는 원본 값을 반올림 없이 그대로 찍는다.
///
/// 웹에서는 03a5c791 로 삭제되었다. 축약이 필요한 자리는 [formatCurrencyShort] 를 쓰고,
/// 남은 호출부가 이관되면 제거한다.
String formatKRWCompact(double value) {
  final abs = value.abs();
  final sign = value < 0 ? '-' : '';
  if (abs < _man) return _grp.format(value);
  final man = (abs / _man).round();
  final eok = man ~/ 10000;
  final rest = man % 10000;
  if (eok == 0) return '$sign${_int0.format(man)}만';
  if (rest > 0) return '$sign$eok억 ${_int0.format(rest)}만';
  return '$sign$eok억';
}

/// 천단위 구분만 넣은 표기(웹 `toLocaleString('ko-KR')`). 축약하면 안 되는 자리 —
/// 라운드 생성 금액 입력, 마이페이지 라운드 카드, 지갑 기준통화 잔고 — 에서 쓴다.
/// 웹 기본값과 같이 소수는 3자리까지 남긴다.
String formatGrouped(num value) => _grp.format(value);

/// 통화별 금액, 단위 포함. 원화는 축약 없이 원 단위 전액을 찍는다. §8.5.3
///
/// USDT 는 템플릿이 `$${값}` 이라 음수에서 기호 뒤에 마이너스가 온다(`$-12.35`). 웹 동작 그대로다.
String formatCurrency(double value, String baseCurrency) {
  if (baseCurrency == 'USDT') return '\$${_fix2.format(value)}';
  return '${_int0.format(_jsRound(value))}원';
}

/// 통화별 금액, 단위 없음. §8.5.4
String formatCurrencyCompact(double value, String baseCurrency) {
  if (baseCurrency == 'USDT') return '\$${_fix2.format(value)}';
  return _int0.format(_jsRound(value));
}

/// 차트 축·툴팁처럼 폭이 좁은 자리 전용 축약.
///
/// [formatCurrency] 와 두 가지가 다르다 — 억과 만 사이에 공백이 없고, USDT 는 부호가
/// `$` 앞에 온다(`-$1.2M`).
String formatCurrencyShort(double value, String baseCurrency) {
  final abs = value.abs();
  final sign = value < 0 ? '-' : '';
  if (baseCurrency == 'USDT') {
    if (abs >= 1000000) return '$sign\$${(abs / 1000000).toStringAsFixed(1)}M';
    if (abs >= 10000) return '$sign\$${(abs / 1000).toStringAsFixed(1)}K';
    return '$sign\$${_upto2.format(abs)}';
  }
  if (abs < _man) return '$sign${_int0.format(abs.round())}';
  final man = (abs / _man).round();
  final eok = man ~/ 10000;
  final rest = man % 10000;
  if (eok == 0) return '$sign${_int0.format(man)}만';
  if (rest > 0) return '$sign$eok억${_int0.format(rest)}만';
  return '$sign$eok억';
}

/// 법정통화 환산 표시. §8.5.5
String formatFiatEstimate(double value, String baseCurrency) =>
    '≈ ${formatCurrency(value, baseCurrency)}';

/// 코인 수량. 조건은 절댓값이 아니라 원본 값 기준이라 음수는 마지막 분기로 떨어진다. §8.5.6
String formatQuantity(double quantity) {
  final shown = _floorQuantity(quantity);
  if (quantity >= 1000000) return _int0.format(shown);
  if (quantity >= 1000) return _fix2.format(shown);
  if (quantity >= 1) return _fix4.format(shown);
  return _f4to8.format(shown);
}

/// 코인 수량에서 끝에 붙는 0 을 뺀 것. 14.5 · 0.0612 · 1,850
String formatQuantityTrimmed(double quantity) => _upto8.format(quantity);

/// 목록의 좁은 칸에 적는 코인 수량. 12,345,678 · 1,850.25 · 14.5
String formatQuantityShort(double quantity) =>
    _upto8.format(_floorQuantity(quantity));

/// 수가 커질수록 소수를 줄이고, 실제보다 많아 보이지 않게 내림한 수량.
double _floorQuantity(double quantity) {
  final digits = quantity >= 1000000
      ? 0
      : quantity >= 1000
      ? 2
      : quantity >= 1
      ? 4
      : 8;
  return quantity.dec.floor(scale: digits).toDouble();
}

/// 가격. **통화 기호를 붙이지 않는다**. §8.5.7
String formatPrice(double price, String baseCurrency) {
  if (baseCurrency == 'SOL') {
    if (price >= 1) return _fix4.format(price);
    if (price >= 0.0001) return _f4to8.format(price);
    return price.toStringAsExponential(2);
  }
  if (baseCurrency == 'USDT') {
    if (price >= 100) return _fix2.format(price);
    if (price >= 1) return _f2to4.format(price);
    return _f4to8.format(price);
  }
  final abs = price.abs();
  if (abs >= 100 || abs == 0) return _grp.format(price);
  if (abs >= 10) return _f1to3.format(price);
  if (abs >= 1) return _f2to3.format(price);
  return _f3to8.format(price);
}

/// 전일 대비 오르내린 금액. 부호를 함께 적는다.
String formatPriceChange(double change, String baseCurrency) {
  final abs = change.abs();
  return withSign(
    change,
    baseCurrency == 'USDT'
        ? formatPrice(abs, baseCurrency)
        : _upto8.format(abs),
  );
}

/// 오르면 +, 내리면 − 를 앞에 붙인다. 이미 절댓값으로 적은 글자를 받는다.
String withSign(num value, String text) {
  if (value > 0) return '+$text';
  if (value < 0) return '\u2212$text';
  return text;
}

/// 화면에 적히는 자리까지 반올림한 값. 0원으로 적히는 손익에 부호나 색이 붙지 않게 먼저 다듬는다.
double roundToDisplay(double value, String baseCurrency) =>
    double.parse(value.toStringAsFixed(baseCurrency == 'USDT' ? 2 : 0));

/// 손익 금액. 부호를 함께 적는다. +363,053원 · −$5.20
String formatProfit(double value, String baseCurrency) => withSign(
  roundToDisplay(value, baseCurrency),
  formatCurrency(value.abs(), baseCurrency),
);

/// 손익 금액에서 원 단위를 뺀 것. 목록의 칸에 쓴다.
String formatProfitCompact(double value, String baseCurrency) => withSign(
  roundToDisplay(value, baseCurrency),
  formatCurrencyCompact(value.abs(), baseCurrency),
);

/// 거래대금. 좁은 칸에 들어가도록 큰 단위로 줄인다. 1,294억 · 3,200만 · $1.3B
String formatVolume(double volume, String baseCurrency) {
  if (baseCurrency == 'USDT') {
    for (final (size, unit) in const [(1e9, 'B'), (1e6, 'M'), (1e3, 'K')]) {
      if (volume >= size) {
        return '\$${(volume / size).toStringAsFixed(1)}$unit';
      }
    }
    return '\$${volume.floor()}';
  }
  if (volume >= 1e8) return '${_int0.format((volume / 1e8).floor())}억';
  if (volume >= _man) return '${_int0.format((volume / _man).floor())}만';
  return _int0.format(volume.floor());
}

/// 변동률. 입력은 비율이다(0.0234 = 2.34%).
String formatChangeRate(double rate) => formatProfitPercent(rate * 100);

/// 화면에 적히는 자리까지 반올림한 퍼센트. 0.00% 로 적히는 값에 부호나 색이 붙지 않게 먼저 다듬는다.
double roundPercent(double percent) =>
    double.parse(percent.toStringAsFixed(2));

/// 수익률. **입력은 퍼센트 값 그 자체다**(12.34 → `+12.34%`). 티커 [formatChangeRate] 의 입력이
/// 비율(0.0234)인 것과 단위가 다르다(사양서 §1.8-5). 랭킹·복기가 이 함수를 쓴다.
String formatProfitPercent(double percent) {
  final shown = roundPercent(percent);
  return withSign(shown, '${shown.abs().toStringAsFixed(2)}%');
}

/// 소액 자산 필터 기준값. §8.5.11
const Map<String, double> smallAmountThresholds = {'KRW': 1000, 'USDT': 1};

double smallAmountThreshold(String baseCurrency) =>
    smallAmountThresholds[baseCurrency] ?? 1;
