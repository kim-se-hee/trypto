import { useState, useMemo, useCallback } from "react";
import { EstimateNotice } from "@/components/regret/EstimateNotice";
import { cn } from "@/lib/utils";
import { formatCurrency, formatCurrencyCompact, formatCurrencyShort } from "@/lib/formatters";
import { useIsMobile } from "@/hooks/useMediaQuery";
import type { RegretSummary, AssetSnapshot, ViolationMarker } from "@/lib/types/regret";
import { getTickInterval } from "@/lib/types/regret";

interface RegretChartProps {
  summary: RegretSummary;
  snapshots: AssetSnapshot[];
  markers: ViolationMarker[];
  simulationLine: number[];      // 활성 규칙 조합 시뮬레이션
  btcHoldValues: number[] | null; // null이면 비활성
  hasEnabledRules: boolean;
  totalDays: number;
}

// SVG 는 viewBox 를 화면 폭에 맞춰 통째로 줄인다. 데스크톱 비율(700×280)을 좁은 화면에 그대로 쓰면
// 높이가 납작해지고 축 글자도 같은 비율로 줄어 읽을 수 없다. 좁은 화면은 좌표계를 따로 쓴다.
const DESKTOP_METRICS = {
  w: 700,
  h: 280,
  pad: { top: 20, right: 20, bottom: 32, left: 60 },
  fontSize: 10,
} as const;

const MOBILE_METRICS = {
  w: 360,
  h: 250,
  pad: { top: 14, right: 10, bottom: 26, left: 42 },
  fontSize: 8,
} as const;

/** 라운드 전체를 합친 그래프라 거래소 기축통화가 섞인다. 서버가 원화로 환산해 내려준다. */
const CHART_CURRENCY = "KRW";

/** 위반 손실은 양수가 손해다. 부호에 따라 같은 숫자라도 정반대의 이야기가 된다. */
function describeViolationLoss(summary: RegretSummary): string {
  if (summary.totalViolations === 0) return "원칙을 어긴 거래가 없습니다.";
  const amount = formatCurrency(Math.abs(summary.totalViolationLoss), CHART_CURRENCY);
  if (summary.totalViolationLoss > 0) return `원칙만 지켰다면 ${amount} 더 벌었습니다.`;
  return `원칙을 어긴 게 오히려 ${amount} 이득이었습니다.`;
}

export function RegretChart({
  summary,
  snapshots,
  markers,
  simulationLine,
  btcHoldValues,
  hasEnabledRules,
  totalDays,
}: RegretChartProps) {
  const [hoveredIndex, setHoveredIndex] = useState<number | null>(null);
  const isMobile = useIsMobile();
  // 두 상수 중 하나를 가리키므로 참조가 그대로다. 아래 합성 결과가 매 렌더 다시 계산되지 않는다.
  const { w: W, h: H, pad: PAD, fontSize: AXIS_FONT_SIZE } = isMobile ? MOBILE_METRICS : DESKTOP_METRICS;

  const chartData = useMemo(() => {
    if (snapshots.length < 2) return null;

    const allValues = [
      ...snapshots.map((s) => s.actual),
      ...simulationLine,
      ...(btcHoldValues ?? []),
    ];
    const minVal = Math.min(...allValues);
    const maxVal = Math.max(...allValues);
    const valPad = (maxVal - minVal) * 0.1 || 1;
    const yMin = minVal - valPad;
    const yMax = maxVal + valPad;

    const plotW = W - PAD.left - PAD.right;
    const plotH = H - PAD.top - PAD.bottom;
    const n = snapshots.length;

    const getX = (i: number) => PAD.left + (i / (n - 1)) * plotW;
    const getY = (val: number) => PAD.top + (1 - (val - yMin) / (yMax - yMin)) * plotH;

    const toPath = (values: number[]) =>
      values.map((v, i) => `${i === 0 ? "M" : "L"}${getX(i).toFixed(1)},${getY(v).toFixed(1)}`).join(" ");

    const actualPath = toPath(snapshots.map((s) => s.actual));
    const simPath = toPath(simulationLine);
    const btcPath = btcHoldValues ? toPath(btcHoldValues) : null;

    // Y축 눈금
    // 눈금값은 반올림하지 않는다. USDT처럼 소수 단위 자산은 반올림하면 눈금이 서로 겹친다.
    const yTicks = Array.from({ length: 5 }, (_, i) => {
      const val = yMin + ((yMax - yMin) / 4) * i;
      return { value: val, y: getY(val) };
    });

    // X축 라벨 — 시즌 기간에 따라 adaptive 간격. 좁은 화면은 폭이 절반이라 라벨도 절반만 세운다.
    const tickInterval = getTickInterval(totalDays) * (isMobile ? 2 : 1);
    const xLabels: { date: string; x: number }[] = [];
    for (let i = 0; i < n; i += tickInterval) {
      xLabels.push({ date: snapshots[i].date, x: getX(i) });
    }
    // 마지막 날짜가 빠지면 추가 (단, 직전 라벨과 너무 가까우면 생략)
    const lastLabel = xLabels[xLabels.length - 1];
    if (lastLabel?.date !== snapshots[n - 1].date && n - 1 - (xLabels.length - 1) * tickInterval > tickInterval / 2) {
      xLabels.push({ date: snapshots[n - 1].date, x: getX(n - 1) });
    }

    // 위반 마커 — snapshot index 기준으로 매핑. 날짜당 하나이며 어긴 원칙은 구분하지 않는다.
    const violatedIndexes = new Set<number>();
    const markerPoints: { x: number; y: number }[] = [];
    for (const m of markers) {
      const idx = snapshots.findIndex((s) => s.date === m.date);
      if (idx === -1) continue;
      violatedIndexes.add(idx);
      markerPoints.push({ x: getX(idx), y: getY(m.value) });
    }

    // 호버
    const hoverPoints = snapshots.map((s, i) => ({
      x: getX(i),
      actualY: getY(s.actual),
      simY: getY(simulationLine[i]),
      btcY: btcHoldValues ? getY(btcHoldValues[i]) : null,
      violated: violatedIndexes.has(i),
    }));

    return { actualPath, simPath, btcPath, yTicks, xLabels, markerPoints, hoverPoints };
  }, [snapshots, markers, simulationLine, btcHoldValues, totalDays, isMobile, W, H, PAD]);

  const handleMouseMove = useCallback(
    (e: React.MouseEvent<SVGSVGElement>) => {
      if (!chartData) return;
      const rect = e.currentTarget.getBoundingClientRect();
      const mouseX = ((e.clientX - rect.left) / rect.width) * W;
      let closest = 0;
      let minDist = Infinity;
      chartData.hoverPoints.forEach((pt, i) => {
        const d = Math.abs(pt.x - mouseX);
        if (d < minDist) { minDist = d; closest = i; }
      });
      setHoveredIndex(closest);
    },
    [chartData, W],
  );

  return (
    <div className="rounded-xl border border-border bg-card p-4 sm:p-6">
      {/* 상단 요약 */}
      <div className="mb-5">
        <p className="flex items-center gap-1.5 text-xs font-medium text-muted-foreground">
          위반 손실
          <EstimateNotice />
        </p>
        <p className={cn(
          "mt-1 font-mono text-2xl font-bold tabular-nums sm:text-3xl",
          summary.totalViolationLoss > 0 ? "text-negative" : "text-positive",
        )}>
          {summary.totalViolationLoss < 0 ? "-" : ""}
          {formatCurrency(Math.abs(summary.totalViolationLoss), CHART_CURRENCY)}
        </p>
        <p className="mt-1 text-xs text-muted-foreground">{describeViolationLoss(summary)}</p>
      </div>

      {/* 3-stat 카드 — 좁은 화면에서는 자릿수를 다 세우면 칸을 넘친다. 억·만 단위로 줄여 적는다. */}
      <div className="mb-6 grid grid-cols-3 gap-2 sm:gap-3">
        <div className="rounded-xl bg-secondary/50 px-2.5 py-2.5 sm:px-3 sm:py-3">
          <p className="text-[11px] font-medium text-muted-foreground">실제 자산</p>
          <p className="mt-1 font-mono text-sm font-bold tabular-nums sm:text-base">
            <span className="sm:hidden">{formatCurrencyShort(summary.actualAsset, CHART_CURRENCY)}</span>
            <span className="hidden sm:inline">{formatCurrencyCompact(summary.actualAsset, CHART_CURRENCY)}</span>
          </p>
        </div>
        <div className="rounded-xl bg-secondary/50 px-2.5 py-2.5 sm:px-3 sm:py-3">
          <p className="text-[11px] font-medium text-muted-foreground">규칙 준수 시</p>
          <p className={cn(
            "mt-1 font-mono text-sm font-bold tabular-nums sm:text-base",
            summary.ruleFollowedAsset > summary.actualAsset ? "text-positive" : "",
          )}>
            <span className="sm:hidden">{formatCurrencyShort(summary.ruleFollowedAsset, CHART_CURRENCY)}</span>
            <span className="hidden sm:inline">{formatCurrencyCompact(summary.ruleFollowedAsset, CHART_CURRENCY)}</span>
          </p>
        </div>
        <div className="rounded-xl bg-secondary/50 px-2.5 py-2.5 sm:px-3 sm:py-3">
          <p className="text-[11px] font-medium text-muted-foreground">위반</p>
          <p className="mt-1 font-mono text-base font-bold tabular-nums sm:text-lg">
            {summary.totalViolations}<span className="text-sm font-bold">건</span>
          </p>
        </div>
      </div>

      {/* 차트 — 자산 추이가 아직 없으면 빈 축만 그린다 */}
      {!chartData && (
        <svg viewBox={`0 0 ${W} ${H}`} className="w-full">
          {Array.from({ length: 5 }, (_, i) => {
            const y = PAD.top + ((H - PAD.top - PAD.bottom) / 4) * i;
            return (
              <line
                key={i}
                x1={PAD.left} y1={y}
                x2={W - PAD.right} y2={y}
                stroke="var(--border)" strokeWidth={0.5} strokeDasharray="4 3"
              />
            );
          })}
          <text
            x={W / 2} y={H / 2}
            textAnchor="middle" dominantBaseline="middle"
            fill="var(--muted-foreground)" fontSize={AXIS_FONT_SIZE + 2} fontFamily="inherit"
          >
            아직 집계된 자산 추이가 없습니다
          </text>
        </svg>
      )}

      {chartData && (
        <div className="relative">
          <svg
            viewBox={`0 0 ${W} ${H}`}
            className="w-full"
            onMouseMove={handleMouseMove}
            onMouseLeave={() => setHoveredIndex(null)}
          >
            {/* Y축 그리드 */}
            {chartData.yTicks.map((tick, i) => (
              <g key={i}>
                <line
                  x1={PAD.left} y1={tick.y}
                  x2={W - PAD.right} y2={tick.y}
                  stroke="var(--border)" strokeWidth={0.5} strokeDasharray="4 3"
                />
                <text
                  x={PAD.left - 8} y={tick.y + 1}
                  textAnchor="end" dominantBaseline="middle"
                  fill="var(--muted-foreground)" fontSize={AXIS_FONT_SIZE} fontFamily="inherit"
                >
                  {formatCurrencyShort(tick.value, CHART_CURRENCY)}
                </text>
              </g>
            ))}

            {/* X축 라벨 */}
            {chartData.xLabels.map((l) => (
              <text
                key={l.date} x={l.x} y={H - 6}
                textAnchor="middle" fill="var(--muted-foreground)" fontSize={AXIS_FONT_SIZE} fontFamily="inherit"
              >
                {l.date}
              </text>
            ))}

            {/* BTC 벤치마크 */}
            {chartData.btcPath && (
              <path
                d={chartData.btcPath}
                fill="none" stroke="#f7931a" strokeWidth={1.5}
                strokeLinecap="round" opacity={0.5}
              />
            )}

            {/* 시뮬레이션 라인 (점선) — 규칙 1개 이상 활성일 때만 */}
            {hasEnabledRules && (
              <path
                d={chartData.simPath}
                fill="none" stroke="var(--negative)" strokeWidth={1.8}
                strokeDasharray="6 4" strokeLinecap="round"
              />
            )}

            {/* 실제 라인 */}
            <path
              d={chartData.actualPath}
              fill="none" stroke="var(--primary)" strokeWidth={2.2}
              strokeLinecap="round" strokeLinejoin="round"
            />

            {/* 위반 마커 — 작은 점 */}
            {chartData.markerPoints.map((pt, i) => (
              <circle
                key={i}
                cx={pt.x} cy={pt.y} r={3}
                fill="var(--negative)"
                stroke="var(--card)" strokeWidth={1.5}
              />
            ))}

            {/* 호버 */}
            {hoveredIndex !== null && chartData.hoverPoints[hoveredIndex] && (
              <g>
                <line
                  x1={chartData.hoverPoints[hoveredIndex].x} y1={PAD.top}
                  x2={chartData.hoverPoints[hoveredIndex].x} y2={H - PAD.bottom}
                  stroke="var(--muted-foreground)" strokeWidth={0.5} strokeDasharray="3 2" opacity={0.5}
                />
                <circle
                  cx={chartData.hoverPoints[hoveredIndex].x}
                  cy={chartData.hoverPoints[hoveredIndex].actualY}
                  r={4} fill="var(--primary)" stroke="var(--card)" strokeWidth={2}
                />
                {hasEnabledRules && (
                  <circle
                    cx={chartData.hoverPoints[hoveredIndex].x}
                    cy={chartData.hoverPoints[hoveredIndex].simY}
                    r={4} fill="var(--negative)" stroke="var(--card)" strokeWidth={2}
                  />
                )}
                {chartData.hoverPoints[hoveredIndex].btcY !== null && (
                  <circle
                    cx={chartData.hoverPoints[hoveredIndex].x}
                    cy={chartData.hoverPoints[hoveredIndex].btcY!}
                    r={4} fill="#f7931a" stroke="var(--card)" strokeWidth={2}
                  />
                )}
              </g>
            )}
          </svg>

          {/* 툴팁 */}
          {hoveredIndex !== null && snapshots[hoveredIndex] && (() => {
            const pct = (chartData.hoverPoints[hoveredIndex].x / W) * 100;
            const nearRight = pct > 75;
            return (
              <div
                className="pointer-events-none absolute top-0 z-10 whitespace-nowrap rounded-xl border border-popover-border bg-popover px-3 py-2 text-xs text-popover-foreground shadow-dialog"
                style={{
                  left: `${pct}%`,
                  transform: nearRight ? "translateX(-100%)" : "translateX(0%)",
                }}
              >
                <p className="mb-1 font-semibold">{snapshots[hoveredIndex].fullDate}</p>
                <p>
                  <span className="mr-1.5 inline-block h-1.5 w-1.5 rounded-full bg-primary" />
                  실제: {formatCurrencyShort(snapshots[hoveredIndex].actual, CHART_CURRENCY)}
                </p>
                {hasEnabledRules && (
                  <p>
                    <span className="mr-1.5 inline-block h-1.5 w-1.5 rounded-full bg-negative" />
                    시뮬레이션: {formatCurrencyShort(simulationLine[hoveredIndex], CHART_CURRENCY)}
                  </p>
                )}
                {btcHoldValues && (
                  <p>
                    <span className="mr-1.5 inline-block h-1.5 w-1.5 rounded-full" style={{ backgroundColor: "#f7931a" }} />
                    BTC 홀드: {formatCurrencyShort(btcHoldValues[hoveredIndex], CHART_CURRENCY)}
                  </p>
                )}
                {chartData.hoverPoints[hoveredIndex].violated && (
                  <p className="mt-1 border-t border-divider pt-1 font-semibold text-negative">
                    규칙 위반
                  </p>
                )}
              </div>
            );
          })()}
        </div>
      )}

      {/* 범례 */}
      <div className="mt-4 flex flex-wrap items-center gap-x-5 gap-y-1.5 text-xs text-muted-foreground">
        <div className="flex items-center gap-1.5">
          <span className="inline-block h-0.5 w-4 rounded-full bg-primary" />
          <span>실제</span>
        </div>
        {hasEnabledRules && (
          <div className="flex items-center gap-1.5">
            <span className="inline-block h-[3px] w-4 border-b-2 border-dashed border-negative" />
            <span>규칙 준수 시뮬레이션</span>
          </div>
        )}
        {btcHoldValues && (
          <div className="flex items-center gap-1.5">
            <span className="inline-block h-0.5 w-4 rounded-full" style={{ backgroundColor: "#f7931a", opacity: 0.5 }} />
            <span>BTC 홀드</span>
          </div>
        )}
        <div className="flex items-center gap-1.5">
          <span className="inline-block h-2 w-2 rounded-full bg-negative" />
          <span>위반 지점</span>
        </div>
      </div>
    </div>
  );
}
