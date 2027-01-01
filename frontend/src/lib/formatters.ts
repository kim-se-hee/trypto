/**
 * 통합 숫자 포맷 유틸리티.
 * 모든 페이지에서 이 파일의 함수만 사용한다.
 */

// ── KRW 약어 (억/만원, 단위 포함 — 라운드 설정값·안내 문구 전용.
//    만원 미만을 반올림하므로 잔고·자산 표시에는 쓰지 않는다) ──

export function formatKRW(value: number): string {
  const abs = Math.abs(value);
  const sign = value < 0 ? "-" : "";
  if (abs < 1_0000) return `${sign}${Math.round(abs).toLocaleString("ko-KR")}원`;
  const man = Math.round(abs / 1_0000);
  const eok = Math.floor(man / 1_0000);
  const rest = man % 1_0000;
  if (eok === 0) return `${sign}${man.toLocaleString("ko-KR")}만원`;
  if (rest > 0) return `${sign}${eok}억 ${rest.toLocaleString("ko-KR")}만원`;
  return `${sign}${eok}억원`;
}

// ── 통화별 금액 포맷 (단위 포함, 카드/요약용) ─────────────────

export function formatCurrency(value: number, baseCurrency: string): string {
  if (baseCurrency === "USDT") {
    return `$${value.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  }
  return `${Math.round(value).toLocaleString("ko-KR")}원`;
}

// ── 통화별 금액 포맷 (단위 없음, 테이블용) ────────────────────

export function formatCurrencyCompact(value: number, baseCurrency: string): string {
  if (baseCurrency === "USDT") {
    return `$${value.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  }
  return Math.round(value).toLocaleString("ko-KR");
}

// ── 통화별 금액 약어 (차트 축·툴팁처럼 폭이 좁은 자리 전용) ──

export function formatCurrencyShort(value: number, baseCurrency: string): string {
  const abs = Math.abs(value);
  const sign = value < 0 ? "-" : "";
  if (baseCurrency === "USDT") {
    if (abs >= 1_000_000) return `${sign}$${(abs / 1_000_000).toFixed(1)}M`;
    if (abs >= 10_000) return `${sign}$${(abs / 1_000).toFixed(1)}K`;
    return `${sign}$${abs.toLocaleString("en-US", { maximumFractionDigits: 2 })}`;
  }
  if (abs < 1_0000) return `${sign}${Math.round(abs).toLocaleString("ko-KR")}`;
  const man = Math.round(abs / 1_0000);
  const eok = Math.floor(man / 1_0000);
  const rest = man % 1_0000;
  if (eok === 0) return `${sign}${man.toLocaleString("ko-KR")}만`;
  if (rest > 0) return `${sign}${eok}억${rest.toLocaleString("ko-KR")}만`;
  return `${sign}${eok}억`;
}

// ── 법정통화 환산 표시 (≈ 접두사 포함) ──────────────────────

export function formatFiatEstimate(value: number, baseCurrency: string): string {
  return `≈ ${formatCurrency(value, baseCurrency)}`;
}

// ── 코인 수량 포맷 ──────────────────────────────────────────

export function formatQuantity(quantity: number): string {
  if (quantity >= 1_000_000) return quantity.toLocaleString("en-US", { minimumFractionDigits: 0, maximumFractionDigits: 0 });
  if (quantity >= 1_000) return quantity.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  if (quantity >= 1) return quantity.toLocaleString("en-US", { minimumFractionDigits: 4, maximumFractionDigits: 4 });
  return quantity.toLocaleString("en-US", { minimumFractionDigits: 4, maximumFractionDigits: 8 });
}

// ── 가격 포맷 (통화 기호 포함, 정밀도 자동) ──────────────────

export function formatPrice(price: number, baseCurrency: string): string {
  if (baseCurrency === "SOL") {
    if (price >= 1) return price.toLocaleString("en-US", { minimumFractionDigits: 4, maximumFractionDigits: 4 });
    if (price >= 0.0001) return price.toLocaleString("en-US", { minimumFractionDigits: 4, maximumFractionDigits: 8 });
    return price.toExponential(2);
  }
  if (baseCurrency === "USDT") {
    if (price >= 100) return price.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
    if (price >= 1) return price.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 4 });
    return price.toLocaleString("en-US", { minimumFractionDigits: 4, maximumFractionDigits: 8 });
  }
  // 거래소처럼 싼 코인일수록 소수를 더 길게 적는다. 16.0 · 5.90 · 0.524
  const abs = Math.abs(price);
  const minimumFractionDigits = abs >= 100 || abs === 0 ? 0 : abs >= 10 ? 1 : abs >= 1 ? 2 : 3;
  return price.toLocaleString("ko-KR", {
    minimumFractionDigits,
    maximumFractionDigits: abs >= 1 ? 3 : 8,
  });
}

/** 전일 대비 오르내린 금액. 부호를 함께 적는다. */
export function formatPriceChange(change: number, baseCurrency: string): string {
  const abs = Math.abs(change);
  const text =
    baseCurrency === "USDT"
      ? formatPrice(abs, baseCurrency)
      : abs.toLocaleString("ko-KR", { maximumFractionDigits: 8 });
  return withSign(change, text);
}

// ── 거래대금 포맷 ──────────────────────────────────────────

const USDT_VOLUME_UNITS: [number, string][] = [
  [1_000_000_000, "B"],
  [1_000_000, "M"],
  [1_000, "K"],
];

/** 좁은 칸에 들어가도록 큰 단위로 줄인다. 1,294억 · 3,200만 · $1.3B */
export function formatVolume(volume: number, baseCurrency: string): string {
  if (baseCurrency === "USDT") {
    const unit = USDT_VOLUME_UNITS.find(([size]) => volume >= size);
    return unit ? `$${(volume / unit[0]).toFixed(1)}${unit[1]}` : `$${Math.floor(volume)}`;
  }
  if (volume >= 1_0000_0000) return `${Math.floor(volume / 1_0000_0000).toLocaleString("ko-KR")}억`;
  if (volume >= 1_0000) return `${Math.floor(volume / 1_0000).toLocaleString("ko-KR")}만`;
  return Math.floor(volume).toLocaleString("ko-KR");
}

// ── 변동률 포맷 ──────────────────────────────────────────

export function formatChangeRate(rate: number): string {
  return formatProfitPercent(rate * 100);
}

/** 수익률. 등락률과 달리 퍼센트 값 그대로 받는다. 12.34 → +12.34% */
export function formatProfitPercent(percent: number): string {
  // 반올림해서 0.00% 가 되는 값에는 부호를 붙이지 않는다.
  const shown = Number(percent.toFixed(2));
  return withSign(shown, `${Math.abs(shown).toFixed(2)}%`);
}

/** 오르면 +, 내리면 − 를 앞에 붙인다. 이미 절댓값으로 적은 글자를 받는다. */
export function withSign(value: number, text: string): string {
  if (value > 0) return `+${text}`;
  if (value < 0) return `\u2212${text}`;
  return text;
}

// ── 손익 포맷 ────────────────────────────────────────────

/** 화면에 적히는 자리까지 반올림한 값. 0원으로 적히는 손익에 부호나 색이 붙지 않게 먼저 다듬는다. */
export function roundToDisplay(value: number, baseCurrency: string): number {
  return Number(value.toFixed(baseCurrency === "USDT" ? 2 : 0));
}

/** 손익 금액. 부호를 함께 적는다. +363,053원 · −$5.20 */
export function formatProfit(value: number, baseCurrency: string): string {
  return withSign(roundToDisplay(value, baseCurrency), formatCurrency(Math.abs(value), baseCurrency));
}

/** 손익 금액에서 원 단위를 뺀 것. 표의 칸에 쓴다. */
export function formatProfitCompact(value: number, baseCurrency: string): string {
  return withSign(roundToDisplay(value, baseCurrency), formatCurrencyCompact(Math.abs(value), baseCurrency));
}

// ── 소액 필터 기준값 ──────────────────────────────────────

export const SMALL_AMOUNT_THRESHOLD: Record<string, number> = {
  KRW: 1_000,
  USDT: 1,
};
