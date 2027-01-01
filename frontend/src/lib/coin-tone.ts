export type CoinTone = "violet" | "yellow" | "teal" | "blue" | "pink";

const KNOWN_TONES: Record<string, CoinTone> = {
  BTC: "yellow",
  ETH: "violet",
  XRP: "teal",
  SOL: "pink",
  USDT: "teal",
};

const LETTER_TONES: CoinTone[] = ["violet", "yellow", "teal", "blue"];

const ALL_TONES: CoinTone[] = ["yellow", "teal", "violet", "pink", "blue"];

/** 코인을 나타내는 색. 앱의 coin_icon.dart 와 같은 식이어야 같은 코인이 웹과 앱에서 같은 색으로 보인다. */
export function coinTone(symbol: string): CoinTone {
  const sum = [...symbol].reduce((total, char) => total + char.charCodeAt(0), 0);
  return KNOWN_TONES[symbol] ?? LETTER_TONES[sum % LETTER_TONES.length];
}

/**
 * 도넛 차트에 함께 놓이는 코인들의 색. 색이 겹치면 조각을 구분할 수 없어 남는 색으로 바꿔 준다.
 * 널리 알려진 코인부터 제 색을 갖는다. 색보다 코인이 많으면 못 받은 코인은 빠진다.
 *
 * 시세가 움직여 순위가 바뀌어도 색이 뒤바뀌지 않도록 받은 순서가 아니라 심볼 순서로 나눈다.
 */
export function assignTones(symbols: string[]): Map<string, CoinTone> {
  const ordered = [...symbols].sort((a, b) => {
    const knownFirst = Number(b in KNOWN_TONES) - Number(a in KNOWN_TONES);
    return knownFirst || (a < b ? -1 : 1);
  });

  const assigned = new Map<string, CoinTone>();
  const used = new Set<CoinTone>();
  const take = (symbol: string, tone: CoinTone | undefined) => {
    if (!tone || used.has(tone)) return;
    assigned.set(symbol, tone);
    used.add(tone);
  };

  ordered.forEach((symbol) => take(symbol, coinTone(symbol)));
  ordered
    .filter((symbol) => !assigned.has(symbol))
    .forEach((symbol) => take(symbol, ALL_TONES.find((tone) => !used.has(tone))));
  return assigned;
}
