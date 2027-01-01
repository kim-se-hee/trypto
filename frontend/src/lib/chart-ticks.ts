import type { CandleInterval } from "@/lib/api/candle-api";

/** 60,000,000 · 70,000,000 처럼 딱 떨어지는 가격에만 눈금을 세운다. */
export function priceTicks(min: number, max: number, maxCount: number): number[] {
  const range = max - min;
  if (range <= 0 || maxCount < 1) return [];

  const rough = range / maxCount;
  const unit = 10 ** Math.floor(Math.log10(rough));
  const step = ([1, 2, 5].find((ratio) => ratio * unit >= rough) ?? 10) * unit;

  const first = Math.ceil(min / step);
  const last = Math.floor(max / step);
  // step 을 거듭 더하면 0.1 + 0.2 처럼 실수 오차가 쌓인다. 곱한 뒤 유효숫자를 맞춘다.
  return Array.from({ length: Math.max(0, last - first + 1) }, (_, index) =>
    Number(((first + index) * step).toPrecision(12)),
  );
}

export interface TimeTick {
  index: number;
  label: string;
}

interface TickLevel {
  /** 이 값이 직전 봉과 달라지는 자리에 눈금을 세운다. */
  bucket: (date: Date) => number;
  label: (date: Date) => string;
}

const pad = (value: number) => String(value).padStart(2, "0");

const minutes = (size: number): TickLevel => ({
  bucket: (date) => Math.floor(date.getTime() / (size * 60_000)),
  label: (date) => `${pad(date.getHours())}:${pad(date.getMinutes())}`,
});
const DAY: TickLevel = {
  bucket: (date) => date.getFullYear() * 400 + date.getMonth() * 32 + date.getDate(),
  label: (date) => `${date.getDate()}일`,
};
const MONTH: TickLevel = {
  bucket: (date) => date.getFullYear() * 12 + date.getMonth(),
  label: (date) => `${date.getMonth() + 1}월`,
};
const YEAR: TickLevel = {
  bucket: (date) => date.getFullYear(),
  label: (date) => `${date.getFullYear()}년`,
};

// 앞쪽이 굵은 단위다. 보이는 구간에 굵은 경계가 하나도 없을 만큼 확대했을 때만 다음 단위를 쓴다.
const TICK_LEVELS: Record<CandleInterval, TickLevel[]> = {
  "1m": [minutes(15), minutes(5), minutes(1)],
  "1h": [DAY, minutes(180), minutes(60)],
  "4h": [DAY],
  "1d": [MONTH, DAY],
  "1w": [MONTH, DAY],
  "1M": [YEAR, MONTH],
};

/** 시간 눈금. 글자가 겹치지 않도록 눈금 사이를 봉 minGap 개 이상 띄운다. */
export function timeTicks(times: string[], interval: CandleInterval, minGap: number): TimeTick[] {
  const dates = times.map((time) => new Date(time));

  for (const level of TICK_LEVELS[interval]) {
    const ticks: TimeTick[] = [];
    for (let index = 1; index < dates.length; index += 1) {
      if (level.bucket(dates[index]) === level.bucket(dates[index - 1])) continue;
      const previous = ticks[ticks.length - 1];
      if (previous && index - previous.index < minGap) continue;
      ticks.push({ index, label: level.label(dates[index]) });
    }
    if (ticks.length > 0) return ticks;
  }

  return [];
}
