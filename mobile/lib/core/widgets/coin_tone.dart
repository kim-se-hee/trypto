/// 코인을 나타내는 색.
enum CoinTone { violet, yellow, teal, blue, pink }

const Map<String, CoinTone> _knownTones = {
  'BTC': CoinTone.yellow,
  'ETH': CoinTone.violet,
  'XRP': CoinTone.teal,
  'SOL': CoinTone.pink,
  'USDT': CoinTone.teal,
};

const List<CoinTone> _letterTones = [
  CoinTone.violet,
  CoinTone.yellow,
  CoinTone.teal,
  CoinTone.blue,
];

/// 겹친 코인에게 남는 색을 나눠 줄 때의 순서.
const List<CoinTone> _spareTones = [
  CoinTone.yellow,
  CoinTone.teal,
  CoinTone.violet,
  CoinTone.pink,
  CoinTone.blue,
];

/// 웹 `coin-tone.ts` 와 같은 식이어야 같은 코인이 웹과 앱에서 같은 색으로 보인다.
CoinTone coinToneOf(String symbol) =>
    _knownTones[symbol] ??
    _letterTones[symbol.codeUnits.fold(0, (sum, code) => sum + code) %
        _letterTones.length];

/// 도넛 차트에 함께 놓이는 코인들의 색. 색이 겹치면 조각을 구분할 수 없어 남는 색으로 바꿔 준다.
/// 널리 알려진 코인부터 제 색을 갖는다. 색보다 코인이 많으면 못 받은 코인은 빠진다.
///
/// 시세가 움직여 순위가 바뀌어도 색이 뒤바뀌지 않도록 받은 순서가 아니라 심볼 순서로 나눈다.
Map<String, CoinTone> assignCoinTones(Iterable<String> symbols) {
  final ordered = [...symbols]
    ..sort((a, b) {
      final aKnown = _knownTones.containsKey(a);
      if (aKnown != _knownTones.containsKey(b)) return aKnown ? -1 : 1;
      return a.compareTo(b);
    });

  final assigned = <String, CoinTone>{};
  final spare = [..._spareTones];
  for (final symbol in ordered) {
    final tone = coinToneOf(symbol);
    if (spare.remove(tone)) assigned[symbol] = tone;
  }
  for (final symbol in ordered) {
    if (assigned.containsKey(symbol) || spare.isEmpty) continue;
    assigned[symbol] = spare.removeAt(0);
  }
  return assigned;
}
