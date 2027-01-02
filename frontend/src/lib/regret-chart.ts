import { priceTicks } from "@/lib/chart-ticks";

const MAX_TICKS = 7;

export interface ValueScale {
  min: number;
  max: number;
  ticks: { value: number; label: string }[];
}

/** 그래프에 그리는 모든 선이 위아래로 여유 있게 들어가는 세로축. */
export function valueScale(lines: number[][]): ValueScale {
  const values = lines.flat();
  const low = Math.min(...values);
  const high = Math.max(...values);
  // 자산이 거의 그대로면 몇백 원 차이가 크게 오르내린 것처럼 보인다. 축의 폭을 자산의 1% 아래로 좁히지 않는다.
  const padding = Math.max((high - low) * 0.08, high * 0.005, 1);
  const min = Math.max(0, low - padding);
  const max = high + padding;

  const ticks = priceTicks(min, max, MAX_TICKS);
  const step = ticks.length > 1 ? ticks[1] - ticks[0] : 1;
  return { min, max, ticks: ticks.map((value) => ({ value, label: axisLabel(value, step) })) };
}

/** 세로축에 적는 원화 금액. 눈금 사이가 좁으면 이웃한 눈금이 같은 글자가 되지 않게 소수를 적는다. 2,000만 · 1.05억 */
export function axisLabel(value: number, step: number): string {
  const [unit, suffix] = value >= 1_0000_0000 ? [1_0000_0000, "억"] : value >= 1_0000 ? [1_0000, "만"] : [1, ""];
  const digits = Math.max(0, -Math.floor(Math.log10(Number((step / unit).toPrecision(6)))));
  return `${(value / unit).toLocaleString("ko-KR", { maximumFractionDigits: digits })}${suffix}`;
}

export interface BandPoint {
  /** 몇 번째 날인지. 두 선이 날과 날 사이에서 만나면 소수다. */
  index: number;
  top: number;
  bottom: number;
}

/**
 * 원칙을 어겨서 잃은 돈. 지켰을 때의 선이 실제보다 위에 있는 만큼이다.
 * 어긴 쪽이 이득이었던 구간은 잃은 돈이 아니므로 두께가 0 이 된다.
 */
export function lostBand(actual: number[], ruleFollowed: number[]): BandPoint[] {
  return actual.flatMap((value, index) => {
    const gap = ruleFollowed[index] - value;
    const point = { index, top: Math.max(ruleFollowed[index], value), bottom: value };
    if (index === actual.length - 1) return [point];

    const nextGap = ruleFollowed[index + 1] - actual[index + 1];
    if (gap * nextGap >= 0) return [point];

    const ratio = gap / (gap - nextGap);
    const crossing = value + (actual[index + 1] - value) * ratio;
    return [point, { index: index + ratio, top: crossing, bottom: crossing }];
  });
}

/**
 * 위에서부터 늘어놓은 이름표가 겹치지 않게 gap 만큼 벌린다. 가고 싶은 높이를 받아 실제로 놓을 높이를 돌려준다.
 * 겹치는 것끼리 묶어 그 묶음의 가운데를 지키므로 한쪽으로만 밀려나지 않는다. max 아래로는 내리지 않는다.
 */
export function spreadLabels(centers: number[], gap: number, max: number): number[] {
  const groups: { top: number; size: number }[] = [];
  for (const center of centers) {
    let group = { top: center, size: 1 };
    let above = groups[groups.length - 1];
    while (above && above.top + above.size * gap > group.top) {
      groups.pop();
      const size = above.size + group.size;
      const top = (above.top * above.size + (group.top - above.size * gap) * group.size) / size;
      group = { top, size };
      above = groups[groups.length - 1];
    }
    groups.push(group);
  }

  const placed = groups.flatMap(({ top, size }) => Array.from({ length: size }, (_, index) => top + index * gap));
  const count = placed.length;
  return placed.map((center, index) => Math.min(center, max - (count - 1 - index) * gap));
}

/** 날짜를 며칠마다 적을지. */
function dateTickInterval(totalDays: number, compact: boolean): number {
  const scale = compact ? 2 : 1;
  if (totalDays <= (compact ? 5 : 14)) return 1;
  if (totalDays <= 14) return 2;
  if (totalDays <= 60) return 7 * scale;
  if (totalDays <= 180) return 14 * scale;
  // 한 해가 넘어가면 30일 간격으로도 글자가 겹친다.
  return Math.ceil(totalDays / 360) * 30 * scale;
}

/** 날짜를 적을 자리. 마지막 날은 앞 날짜와 글자가 겹치지 않을 때만 적는다. */
export function dateTicks(totalDays: number, compact: boolean): number[] {
  const interval = dateTickInterval(totalDays, compact);
  const last = totalDays - 1;
  const ticks = Array.from({ length: Math.floor(last / interval) + 1 }, (_, index) => index * interval);
  if (last % interval > interval / 2) ticks.push(last);
  return ticks;
}

/** yyyy-MM-dd 로 시작하는 날짜에서 월과 일만. 12/5 */
export function formatMonthDay(date: string): string {
  return `${Number(date.slice(5, 7))}/${Number(date.slice(8, 10))}`;
}
