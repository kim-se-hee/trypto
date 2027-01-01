import { assignTones, type CoinTone } from "@/lib/coin-tone";
import type { Portfolio } from "@/lib/types/portfolio";

/** 여섯 개까지는 코인을 그대로 늘어놓고, 그보다 많으면 큰 다섯 개만 남긴다. */
const MAX_COINS = 6;

export type SliceTone = CoinTone | "cash" | "rest";

export interface Slice {
  kind: "cash" | "coin" | "rest";
  /** 범례에 적는 짧은 이름 */
  label: string;
  /** 고르면 가운데에 적는 이름 */
  name: string;
  value: number;
  ratio: number;
  tone: SliceTone;
}

/** 조각으로 나온 코인의 색. 같은 화면의 보유 코인 목록이 도넛 차트와 같은 색을 쓰게 한다. */
export function tonesOf(slices: Slice[]): Map<string, CoinTone> {
  const tones = new Map<string, CoinTone>();
  slices.forEach(({ kind, label, tone }) => {
    if (kind === "coin" && tone !== "cash" && tone !== "rest") tones.set(label, tone);
  });
  return tones;
}

/** 도넛 차트의 조각. 기축통화가 맨 앞이고 코인은 평가금액이 큰 순서다. */
export function buildSlices({ baseCurrency, cash, holdings }: Portfolio): Slice[] {
  const coins = holdings
    .map((h) => ({ symbol: h.coinSymbol, name: h.coinName, value: h.currentPrice * h.quantity }))
    .filter((coin) => coin.value > 0)
    .sort((a, b) => b.value - a.value);
  const total = Math.max(cash, 0) + coins.reduce((sum, coin) => sum + coin.value, 0);
  if (total <= 0) return [];

  const shown = coins.length > MAX_COINS ? coins.slice(0, MAX_COINS - 1) : coins;
  const tones = assignTones(shown.map((coin) => coin.symbol));

  const slices: Slice[] = shown.map((coin) => ({
    kind: "coin",
    label: coin.symbol,
    name: coin.name,
    value: coin.value,
    ratio: coin.value / total,
    tone: tones.get(coin.symbol) ?? "rest",
  }));

  if (cash > 0) {
    slices.unshift({
      kind: "cash",
      label: baseCurrency,
      name: `보유 ${baseCurrency}`,
      value: cash,
      ratio: cash / total,
      tone: "cash",
    });
  }

  const restValue = coins.slice(shown.length).reduce((sum, coin) => sum + coin.value, 0);
  if (restValue > 0) {
    slices.push({ kind: "rest", label: "기타", name: "기타", value: restValue, ratio: restValue / total, tone: "rest" });
  }
  return slices;
}

const CENTER_X = 124;
const CENTER_Y = 123;
const OUTER = 119;
const INNER = 80;
const CORNER = 8;
/** 조각 한쪽 끝에 비워 두는 각도(라디안) */
const GAP = 0.0171;

const FULL = Math.PI * 2;

/** 12시를 0 으로 두고 시계 방향으로 잰 각도의 점 */
function point(radius: number, angle: number): string {
  const x = CENTER_X + radius * Math.sin(angle);
  const y = CENTER_Y - radius * Math.cos(angle);
  return `${x.toFixed(2)} ${y.toFixed(2)}`;
}

/** 모서리가 둥근 고리 조각을 그리는 SVG path. start 와 ratio 는 한 바퀴를 1 로 본 값이다. */
export function slicePath(start: number, ratio: number): string {
  if (ratio >= 0.9999) {
    const ring = (r: number) =>
      `M${point(r, 0)}A${r} ${r} 0 1 1 ${point(r, Math.PI)}A${r} ${r} 0 1 1 ${point(r, 0)}Z`;
    return ring(OUTER) + ring(INNER);
  }

  // 아주 얇은 조각은 빈틈과 둥근 모서리가 조각보다 커지지 않게 함께 줄인다.
  const gap = Math.min(GAP, (ratio * FULL) / 4);
  const from = start * FULL + gap;
  const to = (start + ratio) * FULL - gap;
  const half = Math.sin(Math.min((to - from) / 2, Math.PI / 2));
  const outerCorner = Math.min(CORNER, (OUTER * half) / (1 + half));
  const innerCorner = Math.min(CORNER, half < 1 ? (INNER * half) / (1 - half) : CORNER);

  const outerTurn = Math.asin(outerCorner / (OUTER - outerCorner));
  const innerTurn = Math.asin(innerCorner / (INNER + innerCorner));
  const outerEdge = Math.sqrt((OUTER - outerCorner) ** 2 - outerCorner ** 2);
  const innerEdge = Math.sqrt((INNER + innerCorner) ** 2 - innerCorner ** 2);

  const isLarge = (sweep: number) => (sweep > Math.PI ? 1 : 0);
  const corner = (radius: number, end: string) => `A${radius.toFixed(2)} ${radius.toFixed(2)} 0 0 1 ${end}`;

  return [
    `M${point(outerEdge, from)}`,
    corner(outerCorner, point(OUTER, from + outerTurn)),
    `A${OUTER} ${OUTER} 0 ${isLarge(to - from - outerTurn * 2)} 1 ${point(OUTER, to - outerTurn)}`,
    corner(outerCorner, point(outerEdge, to)),
    `L${point(innerEdge, to)}`,
    corner(innerCorner, point(INNER, to - innerTurn)),
    `A${INNER} ${INNER} 0 ${isLarge(to - from - innerTurn * 2)} 0 ${point(INNER, from + innerTurn)}`,
    corner(innerCorner, point(innerEdge, from)),
    "Z",
  ].join("");
}
