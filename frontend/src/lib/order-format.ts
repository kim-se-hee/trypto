/** 잔고와 주문 수량은 서버에서 소수 8자리 내림으로 관리된다. */
export const QUANTITY_SCALE = 8;

/** 주문 총액·잔고 같은 금액의 자릿수. 원화는 1원이 가장 작은 단위지만 달러는 센트까지 의미가 있다. */
export function amountDigits(baseCurrency: string): number {
  return baseCurrency === "KRW" ? 0 : 2;
}

// 10의 거듭제곱을 곱해 내림하면 0.0003 이 0.00029999 로, 1.13 이 1.12 로 깎인다. 실수 곱셈의 오차 때문이다.
// 가까운 값으로 맞춘 뒤 원래보다 커졌을 때만 한 눈금 내린다.
export function floorTo(value: number, digits: number): number {
  const rounded = Number(value.toFixed(digits));
  return rounded > value ? Number((rounded - 10 ** -digits).toFixed(digits)) : rounded;
}

/** 코인 수량끼리 더하고 뺀 값에서 실수 오차를 없앤다. 0.7 + 0.1 은 0.7999999999999999 로 나온다. */
export function roundQuantity(value: number): number {
  return Number(value.toFixed(QUANTITY_SCALE));
}

/** 코인 수량. 실제보다 많아 보이지 않도록 내림해서 8자리까지 적는다. */
export function formatQuantity8(value: number): string {
  return floorTo(value, QUANTITY_SCALE).toLocaleString("ko-KR", {
    minimumFractionDigits: QUANTITY_SCALE,
    maximumFractionDigits: QUANTITY_SCALE,
  });
}

/** 코인 수량에서 끝에 붙는 0 을 뺀 것. 14.5 · 0.0612 · 1,850 */
export function formatQuantityTrimmed(value: number): string {
  return floorTo(value, QUANTITY_SCALE).toLocaleString("ko-KR", { maximumFractionDigits: QUANTITY_SCALE });
}

/** 목록에 적는 코인 수량의 소수 자릿수. 수가 커질수록 줄인다. */
export function quantityDigits(value: number): number {
  if (value >= 1_000_000) return 0;
  if (value >= 1_000) return 2;
  return value >= 1 ? 4 : QUANTITY_SCALE;
}

/** 목록의 좁은 칸에 적는 코인 수량. 12,345,678 · 1,850.25 · 14.5 */
export function formatQuantityShort(value: number): string {
  const digits = quantityDigits(value);
  return floorTo(value, digits).toLocaleString("ko-KR", { maximumFractionDigits: digits });
}

/** 주문 총액과 주문 가능 금액. */
export function formatTotal(value: number, baseCurrency: string): string {
  const digits = amountDigits(baseCurrency);
  return floorTo(value, digits).toLocaleString("ko-KR", {
    minimumFractionDigits: digits,
    maximumFractionDigits: digits,
  });
}
