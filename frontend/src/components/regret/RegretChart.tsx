import { useState, type PointerEvent } from "react";
import { useElementSize } from "@/hooks/useElementSize";
import { formatCurrency, formatCurrencyCompact } from "@/lib/formatters";
import { dateTicks, formatMonthDay, lostBand, spreadLabels, valueScale } from "@/lib/regret-chart";
import type { AssetSnapshot } from "@/lib/types/regret";
import { cn } from "@/lib/utils";

interface RegretChartProps {
  snapshots: AssetSnapshot[];
  /** 원칙을 지켰을 때의 자산. 견주어 볼 원칙이 없으면 null */
  ruleFollowed: number[] | null;
  /** BTC 만 들고 있었을 때의 자산. 껐으면 null */
  btcHold: number[] | null;
  /** 원칙을 어긴 날. yyyy-MM-dd */
  violationDates: string[];
  /** 좁은 화면. 이름표를 선 끝에 붙이지 않고 그래프 아래에 늘어놓는다. */
  compact?: boolean;
}

const WIDE = { height: 390, left: 52, right: 138, bottom: 28, line: 3.5, dot: 8, dotRing: 3 };
const NARROW = { height: 236, left: 46, right: 4, bottom: 26, line: 3, dot: 5, dotRing: 2 };

const PILL_HEIGHT = 45;
const PILL_GAP = 4;
const PICKED_DATE_WIDTH = 46;

interface Series {
  label: string;
  values: number[];
  line: string;
  pill: string;
  dotted?: boolean;
}

/** 실제 자산과 원칙을 지켰을 때의 자산을 겹쳐 그린다. 둘 사이가 어겨서 잃은 돈이다. */
export function RegretChart({ snapshots, ruleFollowed, btcHold, violationDates, compact = false }: RegretChartProps) {
  const hasLine = snapshots.length >= 2;

  return (
    <section
      aria-label="자산 그래프"
      className="panel min-w-0 px-[18px] pt-[22px] pb-4 md:pt-[26px] md:pr-6 md:pb-5 md:pl-7"
    >
      {hasLine ? (
        <Chart
          snapshots={snapshots}
          ruleFollowed={ruleFollowed}
          btcHold={btcHold}
          violationDates={violationDates}
          compact={compact}
        />
      ) : (
        <p className="grid h-[200px] place-items-center text-center text-sm font-medium text-muted-foreground md:h-[300px] md:text-[15px]">
          그래프는 이틀 치 기록이 모이면 그려집니다.
        </p>
      )}
    </section>
  );
}

function Chart({
  snapshots,
  ruleFollowed,
  btcHold,
  violationDates,
  compact,
}: RegretChartProps & { compact: boolean }) {
  const { ref, size } = useElementSize();
  const [picked, setPicked] = useState<number | null>(null);

  const frame = compact ? NARROW : WIDE;
  const plotWidth = Math.max(0, size.width - frame.left - frame.right);
  const plotHeight = frame.height - frame.bottom;
  const last = snapshots.length - 1;

  const actual = snapshots.map((snapshot) => snapshot.actual);
  const series: Series[] = [
    ...(ruleFollowed
      ? [
          {
            label: "규칙 준수 시",
            values: ruleFollowed,
            line: "text-line-followed",
            pill: "bg-primary text-primary-foreground",
          },
        ]
      : []),
    { label: "실제", values: actual, line: "text-line-actual", pill: "bg-brand text-brand-foreground" },
    ...(btcHold
      ? [
          {
            label: "BTC 홀드",
            values: btcHold,
            line: "text-subtle-foreground",
            pill: "bg-muted text-muted-foreground",
            dotted: true,
          },
        ]
      : []),
  ];

  const scale = valueScale(series.map(({ values }) => values));
  const x = (index: number) => frame.left + (index / last) * plotWidth;
  const y = (value: number) => ((scale.max - value) / (scale.max - scale.min)) * plotHeight;
  const path = (values: number[]) => values.map((value, i) => `${i === 0 ? "M" : "L"}${x(i)} ${y(value)}`).join("");

  const band = ruleFollowed ? lostBand(actual, ruleFollowed) : [];
  const bandPath = [
    ...band.map(({ index, top }) => `${x(index)} ${y(top)}`),
    ...[...band].reverse().map(({ index, bottom }) => `${x(index)} ${y(bottom)}`),
  ].join("L");

  const violated = new Set(violationDates);

  const pick = (event: PointerEvent<HTMLDivElement>) => {
    const left = event.clientX - event.currentTarget.getBoundingClientRect().left - frame.left;
    setPicked(Math.min(last, Math.max(0, Math.round((left / plotWidth) * last))));
  };

  // 손가락은 떼도 고른 날이 남는다. 마우스는 그래프를 벗어나면 마지막 날로 돌아간다.
  const clear = (event: PointerEvent) => {
    if (event.pointerType === "mouse") setPicked(null);
  };

  const shownIndex = Math.min(picked ?? last, last);
  const shownDate = snapshots[shownIndex].date;
  const summary = series.map(({ label, values }) => `${label} ${formatCurrency(values[last], "KRW")}`).join(", ");

  return (
    <>
      <div
        ref={ref}
        role="img"
        aria-label={`${formatMonthDay(snapshots[0].date)}부터 ${formatMonthDay(snapshots[last].date)}까지의 자산. 마지막 날 ${summary}`}
        className="relative touch-pan-y select-none"
        style={{ height: frame.height }}
        onPointerDown={pick}
        onPointerMove={pick}
        onPointerLeave={clear}
      >
        {plotWidth > 0 && (
          <>
            <svg width={size.width} height={frame.height} className="absolute inset-0 overflow-visible" fill="none">
              {scale.ticks.map(({ value }) => (
                <line
                  key={value}
                  x1={frame.left}
                  x2={frame.left + plotWidth}
                  y1={y(value)}
                  y2={y(value)}
                  className="stroke-divider"
                  strokeWidth={1.5}
                  strokeLinecap="round"
                  strokeDasharray="1 7"
                />
              ))}
              {band.length > 0 && <path d={`M${bandPath}Z`} className="fill-highlight/45 dark:fill-highlight/60" />}
              {picked !== null && (
                <line
                  x1={x(shownIndex)}
                  x2={x(shownIndex)}
                  y1={0}
                  y2={plotHeight}
                  className="stroke-subtle-foreground/50"
                  strokeWidth={1.5}
                />
              )}
              {[...series]
                .sort((a, b) => Number(b.dotted ?? false) - Number(a.dotted ?? false))
                .map(({ label, values, line, dotted }) => (
                  <path
                    key={label}
                    d={path(values)}
                    className={cn("stroke-current", line)}
                    strokeWidth={dotted ? 2 : frame.line}
                    strokeDasharray={dotted ? "1 6" : undefined}
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  />
                ))}
              {snapshots.map(
                ({ date, actual: value }, index) =>
                  violated.has(date) && (
                    <circle
                      key={date}
                      cx={x(index)}
                      cy={y(value)}
                      r={frame.dot}
                      className="fill-negative stroke-card"
                      strokeWidth={frame.dotRing}
                    />
                  ),
              )}
            </svg>
            <AxisLabels
              ticks={scale.ticks.map(({ value, label }) => ({ label, top: y(value) }))}
              dates={dateTicks(snapshots.length, compact)
                // 고른 날의 날짜표 밑에 깔리는 날짜는 적지 않는다.
                .filter((index) => !compact || picked === null || Math.abs(x(index) - x(shownIndex)) > PICKED_DATE_WIDTH)
                .map((index) => ({
                  index,
                  label: formatMonthDay(snapshots[index].date),
                  left: x(index),
                  align: index === 0 ? "start" : compact && index === last ? "end" : "center",
                }))}
            />
            {compact
              ? picked !== null && (
                  <span
                    className="pointer-events-none absolute bottom-0 rounded-[9px] bg-accent px-2 py-0.5 text-[11.5px] leading-normal font-bold text-accent-foreground"
                    style={{ left: Math.min(x(shownIndex), size.width - 22), translate: "-50% 3px" }}
                  >
                    {formatMonthDay(shownDate)}
                  </span>
                )
              : (
                  <>
                    <EndPills series={series} y={y} left={frame.left + plotWidth + 20} limit={plotHeight} />
                    {picked !== null && (
                      <Tooltip
                        date={shownDate}
                        series={series}
                        index={shownIndex}
                        isViolated={violated.has(shownDate)}
                        left={x(shownIndex)}
                        flipped={shownIndex > last / 2}
                      />
                    )}
                  </>
                )}
          </>
        )}
      </div>
      {compact && (
        <dl className="mt-3.5 mb-3 grid gap-[7px] border-b border-divider pb-3">
          {series.map(({ label, values, line, dotted }) => (
            <div key={label} className="flex items-center justify-between gap-2.5">
              <dt className="flex items-center gap-[9px] text-[13.5px] font-medium text-muted-foreground">
                <LineSample className={line} dotted={dotted} />
                {label}
              </dt>
              <dd className="text-[14.5px] font-bold whitespace-nowrap">{formatCurrency(values[shownIndex], "KRW")}</dd>
            </div>
          ))}
        </dl>
      )}
      <ul className="flex flex-wrap items-center gap-x-4 gap-y-1.5 text-[13px] font-medium text-muted-foreground md:mt-3.5 md:gap-x-[18px] md:text-[13.5px]">
        <li className="flex items-center gap-[7px]">
          <span className="size-[11px] rounded-full bg-negative" />
          원칙을 어긴 날
        </li>
        {ruleFollowed && (
          <li className="flex items-center gap-[7px]">
            <span className="h-3 w-[22px] rounded-[5px] bg-highlight" />
            어겨서 잃은 돈
          </li>
        )}
      </ul>
    </>
  );
}

interface AxisLabelsProps {
  ticks: { label: string; top: number }[];
  dates: { index: number; label: string; left: number; align: "start" | "center" | "end" }[];
}

const ALIGN = { start: "0 0", center: "-50% 0", end: "-100% 0" };

function AxisLabels({ ticks, dates }: AxisLabelsProps) {
  return (
    <div className="pointer-events-none text-[11.5px] leading-[18px] font-medium text-subtle-foreground md:text-xs md:leading-[18px]">
      {ticks.map(({ label, top }) => (
        <span key={label} className="absolute left-0 whitespace-nowrap" style={{ top, translate: "0 -50%" }}>
          {label}
        </span>
      ))}
      {dates.map(({ index, label, left, align }) => (
        <span key={index} className="absolute bottom-0 whitespace-nowrap" style={{ left, translate: ALIGN[align] }}>
          {label}
        </span>
      ))}
    </div>
  );
}

interface EndPillsProps {
  series: Series[];
  y: (value: number) => number;
  left: number;
  limit: number;
}

/** 선이 끝나는 자리 옆에 이름과 마지막 금액을 붙인다. */
function EndPills({ series, y, left, limit }: EndPillsProps) {
  const ends = series
    .map((item) => ({ ...item, value: item.values[item.values.length - 1] }))
    .sort((a, b) => b.value - a.value);
  // 지켰을 때와 실제는 거의 붙어서 끝날 때가 많다. 위쪽 것은 올리고 아래쪽 것은 내려 둘 사이를 벌린다.
  const [upper, lower] = ends.filter(({ dotted }) => !dotted);
  const shift = (label: string) => {
    if (!lower) return 0;
    if (label === upper.label) return -0.38;
    return label === lower.label ? 0.54 : 0;
  };
  const placed = spreadLabels(
    ends.map(({ label, value }) => y(value) + shift(label) * PILL_HEIGHT),
    PILL_HEIGHT + PILL_GAP,
    limit - PILL_HEIGHT / 2,
  );

  return ends.map(({ label, value, pill }, index) => (
    <div
      key={label}
      className={cn(
        "pointer-events-none absolute -translate-y-1/2 rounded-[13px] px-[11px] pt-[5px] pb-1.5 leading-[1.3] whitespace-nowrap",
        pill,
      )}
      style={{ left, top: placed[index] }}
    >
      <span className="block text-xs leading-[1.3] font-semibold">{label}</span>
      <span className="block text-sm leading-[1.3] font-bold">
        {formatCurrencyCompact(value, "KRW")}
      </span>
    </div>
  ));
}

interface TooltipProps {
  date: string;
  series: Series[];
  index: number;
  isViolated: boolean;
  left: number;
  /** 오른쪽 절반에서는 마우스 왼쪽에 띄워 그래프 밖으로 나가지 않게 한다. */
  flipped: boolean;
}

function Tooltip({ date, series, index, isViolated, left, flipped }: TooltipProps) {
  return (
    <div
      className="pointer-events-none absolute top-1 z-10 rounded-[17px] border border-border bg-popover px-4 pt-3 pb-3.5 text-popover-foreground shadow-dialog"
      style={{ left, translate: flipped ? "calc(-100% - 16px) 0" : "16px 0" }}
    >
      <p className="text-[13px] leading-normal font-bold">{date.replaceAll("-", ".")}</p>
      <dl className="mt-1.5 grid gap-1">
        {series.map(({ label, values, line, dotted }) => (
          <div key={label} className="flex items-center justify-between gap-5">
            <dt className="flex items-center gap-2 text-[13px] font-medium text-muted-foreground">
              <LineSample className={line} dotted={dotted} />
              {label}
            </dt>
            <dd className="text-sm font-bold whitespace-nowrap">{formatCurrency(values[index], "KRW")}</dd>
          </div>
        ))}
      </dl>
      {isViolated && (
        <p className="mt-1.5 text-[13px] leading-normal font-semibold text-negative">원칙을 어긴 날</p>
      )}
    </div>
  );
}

function LineSample({ className, dotted = false }: { className: string; dotted?: boolean }) {
  return (
    <svg width={18} height={4} aria-hidden className={cn("shrink-0 stroke-current", className)}>
      <line
        x1={2}
        x2={16}
        y1={2}
        y2={2}
        strokeWidth={dotted ? 2.5 : 3.5}
        strokeLinecap="round"
        strokeDasharray={dotted ? "0.5 5" : undefined}
      />
    </svg>
  );
}
