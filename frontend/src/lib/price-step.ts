/** 가격이 `from` 이상일 때 `-`/`+` 버튼이 한 번에 움직이는 폭. 거래소의 주문 가격 단위와 같다. */
export interface PriceStep {
  from: number;
  step: number;
}

// 100원 이상은 업비트와 빗썸이 같고, 그 아래부터 서로 다르다.
const KRW_PRICE_STEPS: PriceStep[] = [
  { from: 1_000_000, step: 1_000 },
  { from: 500_000, step: 500 },
  { from: 100_000, step: 100 },
  { from: 50_000, step: 50 },
  { from: 10_000, step: 10 },
  { from: 5_000, step: 5 },
  { from: 100, step: 1 },
];

export const UPBIT_PRICE_STEPS: PriceStep[] = [
  ...KRW_PRICE_STEPS,
  { from: 10, step: 0.1 },
  { from: 1, step: 0.01 },
  { from: 0.1, step: 0.001 },
  { from: 0.01, step: 0.0001 },
  { from: 0.001, step: 0.00001 },
  { from: 0.0001, step: 0.000001 },
  { from: 0, step: 0.0000001 },
];

export const BITHUMB_PRICE_STEPS: PriceStep[] = [
  ...KRW_PRICE_STEPS,
  { from: 10, step: 0.01 },
  { from: 1, step: 0.001 },
  { from: 0, step: 0.0001 },
];

// 0.3 ÷ 0.1 이 2.9999999999999996 으로 나오는 것 같은 실수 오차를 덮을 만큼만 둔 여유다.
const EPSILON = 1e-6;

/**
 * 가격을 거래소 단위로 한 칸 올리거나 내린다. 단위에 안 맞는 가격은 그 방향으로 가장 가까운 단위 가격에 맞춘다.
 * 더 내리면 0이 되는 가장 낮은 가격에서는 그대로 둔다.
 */
export function stepPrice(price: number, direction: 1 | -1, steps: PriceStep[]): number {
  // 구간이 시작되는 가격에서 내릴 때는 아래 구간의 단위를 쓴다. 1,000,000원의 한 칸 아래는 999,500원이다.
  const band = steps.find(({ from }) => (direction === 1 ? price >= from : price > from));
  if (!band) return price;

  const ticks = price / band.step;
  const next = direction === 1 ? Math.floor(ticks + EPSILON) + 1 : Math.ceil(ticks - EPSILON) - 1;
  return next > 0 ? Number((next * band.step).toFixed(8)) : price;
}

/**
 * 등락률로 전일 종가를 되짚어 오르내린 금액을 구한다. 등락률은 소수 8자리에서 잘려 오므로 되짚은 값이
 * 1원쯤 어긋날 수 있다. 전일 종가도 거래소 가격 단위에 맞는 값이니 그 단위로 맞춘다.
 */
export function priceChange(price: number, changeRate: number, steps: PriceStep[]): number {
  if (price <= 0 || changeRate <= -1) return 0;

  const previous = price / (1 + changeRate);
  const step = steps.find(({ from }) => previous >= from)?.step;
  const close = step ? Math.round(previous / step) * step : previous;
  return Number((price - close).toFixed(8));
}
