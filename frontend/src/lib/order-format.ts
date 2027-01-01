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

/** 코인 수량. 실제보다 많아 보이지 않도록 내림해서 8자리까지 적는다. */
export function formatQuantity8(value: number): string {
  return floorTo(value, QUANTITY_SCALE).toLocaleString("ko-KR", {
    minimumFractionDigits: QUANTITY_SCALE,
    maximumFractionDigits: QUANTITY_SCALE,
  });
}

/** 주문 총액과 주문 가능 금액. */
export function formatTotal(value: number, baseCurrency: string): string {
  const digits = amountDigits(baseCurrency);
  return floorTo(value, digits).toLocaleString("ko-KR", {
    minimumFractionDigits: digits,
    maximumFractionDigits: digits,
  });
}
