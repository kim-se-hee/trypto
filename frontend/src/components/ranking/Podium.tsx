import cloudLeftDark from "@/assets/images/cloud-left-dark.webp";
import cloudLeftLight from "@/assets/images/cloud-left-light.webp";
import cloudRightDark from "@/assets/images/cloud-right-dark.webp";
import cloudRightLight from "@/assets/images/cloud-right-light.webp";
import trophyBronze from "@/assets/images/trophy-bronze.webp";
import trophyGold from "@/assets/images/trophy-gold.webp";
import trophySilver from "@/assets/images/trophy-silver.webp";
import type { RankingItem } from "@/lib/api/ranking-api";
import { formatProfitPercent } from "@/lib/formatters";
import { cn } from "@/lib/utils";

// 1위를 가운데에 가장 높게 세우고 2위는 왼쪽, 3위는 오른쪽에 둔다.
const STEPS = [
  {
    trophy: trophyGold,
    trophyClassName: "w-[158px]",
    column: "col-start-2",
    step: "h-[184px] bg-highlight text-highlight-foreground",
  },
  {
    trophy: trophySilver,
    trophyClassName: "w-[122px]",
    column: "col-start-1",
    step: "h-[154px] bg-primary text-primary-foreground",
  },
  {
    trophy: trophyBronze,
    trophyClassName: "w-[122px]",
    column: "col-start-3",
    step: "h-[136px] bg-brand text-brand-foreground",
  },
];

const CLOUDS = [
  { light: cloudLeftLight, dark: cloudLeftDark, className: "top-[26px] -left-[46px] w-[210px]" },
  { light: cloudRightLight, dark: cloudRightDark, className: "top-[62px] -right-[34px] w-[220px]" },
];

interface PodiumProps {
  /** 1위부터 3위까지. 참여자가 적으면 셋보다 적다. */
  entries: RankingItem[];
  /** 옆에 코인을 펼쳐 둔 사람. 따로 창을 띄우는 화면에서는 비운다. */
  selectedUserId?: number;
  onSelect: (entry: RankingItem) => void;
}

export function Podium({ entries, selectedUserId, onSelect }: PodiumProps) {
  return (
    <section
      aria-label="1위부터 3위"
      className="relative overflow-hidden rounded-t-[30px] rounded-b-3xl border border-b-0 border-outline-border bg-linear-to-b from-primary-soft to-accent px-4 pt-[26px] md:px-11"
    >
      {CLOUDS.map(({ light, dark, className }) => (
        <div key={light} className={cn("absolute", className)}>
          <img src={light} alt="" className="dark:hidden" />
          <img src={dark} alt="" className="hidden dark:block" />
        </div>
      ))}

      <ol className="relative mx-auto grid max-w-[640px] grid-cols-3 items-end gap-2.5">
        {entries.map((entry, index) => {
          const { trophy, trophyClassName, column, step } = STEPS[index];
          const rate = formatProfitPercent(entry.profitRate);

          return (
            <li key={entry.userId} className={cn("row-start-1 flex min-w-0 flex-col items-center", column)}>
              <img
                src={trophy}
                alt=""
                width={407}
                height={384}
                className={cn("relative z-1 -mb-0.5 h-auto max-md:w-[78%]", trophyClassName)}
              />
              <button
                type="button"
                aria-pressed={selectedUserId === undefined ? undefined : selectedUserId === entry.userId}
                onClick={() => onSelect(entry)}
                className={cn(
                  "pressable @container flex w-full flex-col items-center gap-px rounded-t-[22px] px-1.5 pt-5 leading-[1.2] shadow-[inset_0_9px_0_rgb(255_255_255/.28)] outline-none focus-visible:ring-[3px] focus-visible:ring-ring focus-visible:ring-inset",
                  step,
                )}
              >
                <span className="font-display text-[26px] leading-[1.1]">{entry.rank}</span>
                <span className="max-w-full truncate text-[15px] font-bold">{entry.nickname}</span>
                {/* 좁은 칸에서 수익률이 길면 잘리지 않게 글자를 줄인다 */}
                <span
                  className="font-display leading-[1.3] whitespace-nowrap"
                  style={{ fontSize: `min(23px, ${100 / (rate.length * 0.66)}cqi)` }}
                >
                  {rate}
                </span>
                <span className="max-w-full truncate text-[13px] font-semibold">
                  {entry.tradeCount.toLocaleString("ko-KR")}회 거래
                </span>
              </button>
            </li>
          );
        })}
      </ol>
    </section>
  );
}
