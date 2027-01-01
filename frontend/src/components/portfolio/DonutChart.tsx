import { useState } from "react";
import { CoinIcon } from "@/components/ui/CoinIcon";
import { slicePath, type Slice, type SliceTone } from "@/lib/donut";
import { formatCurrency } from "@/lib/formatters";
import { cn } from "@/lib/utils";

const FILLS: Record<SliceTone, { face: string; edge: string }> = {
  cash: { face: "fill-(--slice-cash)", edge: "fill-(--slice-cash-edge)" },
  yellow: { face: "fill-(--slice-yellow)", edge: "fill-(--slice-yellow-edge)" },
  teal: { face: "fill-(--slice-teal)", edge: "fill-(--slice-teal-edge)" },
  violet: { face: "fill-(--slice-violet)", edge: "fill-(--slice-violet-edge)" },
  pink: { face: "fill-(--slice-pink)", edge: "fill-(--slice-pink-edge)" },
  blue: { face: "fill-(--slice-blue)", edge: "fill-(--slice-blue-edge)" },
  rest: { face: "fill-(--slice-rest)", edge: "fill-(--slice-rest-edge)" },
};

interface DonutChartProps {
  slices: Slice[];
  baseCurrency: string;
}

const percent = (slice: Slice) => `${(slice.ratio * 100).toFixed(1)}%`;

/** 범례에서 조각을 가리키는 동그란 표시. 조각과 같은 색이어야 짝을 찾을 수 있다. */
function SliceIcon({ slice }: { slice: Slice }) {
  if (slice.kind === "coin" && slice.tone !== "rest" && slice.tone !== "cash") {
    return <CoinIcon symbol={slice.label} size={26} tone={slice.tone} />;
  }

  return (
    <span
      aria-hidden="true"
      className={cn(
        "inline-flex size-[26px] shrink-0 items-center justify-center rounded-full font-display text-[11px] leading-none",
        slice.kind === "cash"
          ? "bg-(--slice-cash) shadow-[inset_0_0_0_2px_var(--slice-cash-edge)]"
          : "bg-(--slice-rest) text-card shadow-[inset_0_0_0_2px_var(--slice-rest-edge)]",
      )}
    >
      {slice.kind === "cash" ? (slice.label === "KRW" ? "₩" : "$") : slice.label.charAt(0)}
    </span>
  );
}

/** 총 보유자산이 무엇으로 이루어졌는지 보여 주는 도넛 차트. 조각이나 범례를 짚으면 가운데에 그 금액이 나온다. */
export function DonutChart({ slices, baseCurrency }: DonutChartProps) {
  const [activeLabel, setActiveLabel] = useState<string | null>(null);

  const active = slices.find((slice) => slice.label === activeLabel) ?? null;
  const total = slices.reduce((sum, slice) => sum + slice.value, 0);

  const arcs = slices.map((slice, i) => ({
    slice,
    path: slicePath(
      slices.slice(0, i).reduce((sum, previous) => sum + previous.ratio, 0),
      slice.ratio,
    ),
    isActive: slice === active,
    isFaded: active !== null && slice !== active,
  }));

  const pointing = (label: string) => ({
    onMouseEnter: () => setActiveLabel(label),
    onMouseLeave: () => setActiveLabel(null),
  });
  const motion = "transition-[opacity,transform] duration-[180ms] motion-reduce:transition-none";
  const centerText = formatCurrency(active ? active.value : total, baseCurrency);

  return (
    <section aria-label="자산 구성" className="panel self-start px-5 py-[18px] md:px-6 md:pt-[22px] md:pb-6">
      <h2 className="mb-4 font-display text-[19px] leading-[1.3]">자산 구성</h2>

      <div className="mx-auto max-w-[400px]">
        <div className="relative mx-auto h-[249px] w-[248px]">
          <svg
            viewBox="0 0 248 249"
            role="img"
            aria-label={`자산 구성 도넛 차트: ${slices.map((slice) => `${slice.label} ${percent(slice)}`).join(", ")}`}
            className="block size-full overflow-visible"
          >
            {/* 같은 모양을 조금 내려 깔아 두께를 만든다 */}
            <g transform="translate(0 7)" fillRule="evenodd">
              {arcs.map(({ slice, path, isFaded }) => (
                <path key={slice.label} d={path} className={cn(FILLS[slice.tone].edge, motion, isFaded && "opacity-0")} />
              ))}
            </g>
            <g fillRule="evenodd">
              {arcs.map(({ slice, path, isActive, isFaded }) => (
                <path
                  key={slice.label}
                  d={path}
                  className={cn(
                    FILLS[slice.tone].face,
                    motion,
                    isFaded && "opacity-[.32]",
                    isActive && "-translate-y-[3px]",
                  )}
                  {...pointing(slice.label)}
                />
              ))}
            </g>
          </svg>

          <p className="pointer-events-none absolute top-[46px] left-[44px] flex size-40 flex-col items-center justify-center gap-px text-center">
            <span
              className={cn(
                "max-w-[136px] truncate font-semibold text-muted-foreground",
                active ? "text-sm font-bold" : "text-[13.5px]",
              )}
            >
              {active ? active.name : "총 자산"}
            </span>
            {active && (
              <span className="font-display text-[27px] leading-[1.15] tracking-[-0.02em]">{percent(active)}</span>
            )}
            <span
              className={cn(
                "whitespace-nowrap",
                active ? "text-[13.5px] font-semibold" : "font-display tracking-[-0.025em]",
              )}
              // 금액이 길면 고리에 닿지 않게 글자를 줄인다.
              style={active ? undefined : { fontSize: Math.min(19.5, 250 / centerText.length) }}
            >
              {centerText}
            </span>
          </p>
        </div>

        <ul className="-mx-2.5 mt-4 grid grid-cols-2 gap-x-1">
          {arcs.map(({ slice, isActive, isFaded }) => (
            <li
              key={slice.label}
              tabIndex={0}
              onFocus={() => setActiveLabel(slice.label)}
              onBlur={() => setActiveLabel(null)}
              {...pointing(slice.label)}
              className={cn(
                "flex h-10 min-w-0 cursor-default items-center gap-1.5 rounded-[14px] px-[7px] text-sm font-bold max-[339px]:text-[13px] outline-none transition-[opacity,background-color] duration-[180ms] focus-visible:ring-[3px] focus-visible:ring-ring focus-visible:ring-inset",
                isActive && "bg-muted",
                isFaded && "opacity-[.32]",
              )}
            >
              <SliceIcon slice={slice} />
              <span className="min-w-0 truncate">{slice.label}</span>
              <span className="ml-auto">{percent(slice)}</span>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
