import { Link } from "react-router-dom";
import { ChangeRateBadge } from "@/components/market/ChangeRateBadge";
import { ProfitText } from "@/components/portfolio/ProfitText";
import { CoinIcon } from "@/components/ui/CoinIcon";
import { SortHeader } from "@/components/ui/SortHeader";
import { useSort, type SortDir } from "@/hooks/useSort";
import type { CoinTone } from "@/lib/coin-tone";
import { formatCurrencyCompact, formatPrice, formatProfitCompact, formatQuantity } from "@/lib/formatters";
import { valuateHolding, type ValuedHolding } from "@/lib/portfolio";
import type { Holding } from "@/lib/types/portfolio";
import { cn } from "@/lib/utils";

interface HoldingsTableProps {
  holdings: Holding[];
  baseCurrency: string;
  exchangeKey: string;
  /** 도넛 차트에서 쓴 색. 여기에 없는 코인은 제 색으로 그린다. */
  tones: ReadonlyMap<string, CoinTone>;
  /** 좁은 화면. 일곱 칸이 들어가지 않아 코인, 평가금액, 수익률만 세우고 수량과 손익은 그 아래에 적는다. */
  compact?: boolean;
}

type SortKey = "name" | "quantity" | "avgBuyPrice" | "currentPrice" | "evalAmount" | "profitLoss" | "profitRate";

const COLUMNS: { key: SortKey; label: string; width: string }[] = [
  { key: "name", label: "코인명", width: "w-[23%]" },
  { key: "quantity", label: "보유수량", width: "w-[13%]" },
  { key: "avgBuyPrice", label: "평균매수가", width: "w-[14%]" },
  { key: "currentPrice", label: "현재가", width: "w-[14%]" },
  { key: "evalAmount", label: "평가금액", width: "w-[13%]" },
  { key: "profitLoss", label: "평가손익", width: "w-[12%]" },
  { key: "profitRate", label: "수익률", width: "w-[11%]" },
];

const compareBy = (key: SortKey, dir: SortDir) => (a: ValuedHolding, b: ValuedHolding) => {
  const order = key === "name" ? a.coinSymbol.localeCompare(b.coinSymbol) : a[key] - b[key];
  return dir === "asc" ? order : -order;
};

const ROW_GRID =
  "grid grid-cols-[36px_minmax(0,1fr)_auto_80px] items-center gap-2.5 max-[339px]:grid-cols-[minmax(0,1fr)_auto_76px]";

export function HoldingsTable({
  holdings,
  baseCurrency,
  exchangeKey,
  tones,
  compact = false,
}: HoldingsTableProps) {
  const { sorted, sortKey, sortDir, handleSort } = useSort<ValuedHolding, SortKey>({
    items: holdings.map(valuateHolding),
    defaultKey: "evalAmount",
    comparator: compareBy,
  });
  const sort = { sortKey, sortDir, onSort: handleSort };

  if (compact) {
    return (
      <section aria-label="보유 코인" className="panel px-3.5 pt-4 pb-1">
        <div className="grid grid-cols-[minmax(0,1fr)_auto_80px] items-end gap-2.5 pb-1 text-[12.5px] max-[339px]:grid-cols-[minmax(0,1fr)_auto_76px]">
          <h2 className="text-[17px] leading-[1.2] font-extrabold">보유 코인</h2>
          <SortHeader column="evalAmount" label="평가금액" className="justify-end" {...sort} />
          <SortHeader column="profitRate" label="수익률" className="justify-end" {...sort} />
        </div>
        <ul>
          {sorted.map((h) => (
            <li key={h.coinSymbol} className="border-t border-divider first:border-t-0">
              <Link
                to={`/market?exchange=${exchangeKey}&coin=${encodeURIComponent(h.coinSymbol)}`}
                className={cn(ROW_GRID, "pressable h-[68px]")}
              >
                {/* 아주 좁은 폰에서는 아이콘보다 이름이 보이는 게 낫다 */}
                <CoinIcon
                  symbol={h.coinSymbol}
                  size={36}
                  tone={tones.get(h.coinSymbol)}
                  className="max-[339px]:hidden"
                />
                <span className="min-w-0 leading-[1.3]">
                  <span className="block truncate text-[15px] font-bold">{h.coinName}</span>
                  <span className="block truncate text-[12.5px] font-medium text-subtle-foreground">
                    {formatQuantity(h.quantity)}
                  </span>
                </span>
                <span className="text-right leading-[1.3] whitespace-nowrap">
                  <span className="block text-[15px] font-bold">{formatCurrencyCompact(h.evalAmount, baseCurrency)}</span>
                  <ProfitText
                    value={h.profitLoss}
                    baseCurrency={baseCurrency}
                    className="block text-[12.5px] font-semibold"
                  >
                    {formatProfitCompact(h.profitLoss, baseCurrency)}
                  </ProfitText>
                </span>
                <span className="text-right">
                  <ChangeRateBadge rate={h.profitRate} className="px-2 text-[13px]" />
                </span>
              </Link>
            </li>
          ))}
        </ul>
      </section>
    );
  }

  const cell = "h-20 border-t border-divider pl-3 text-right text-[15px] whitespace-nowrap";

  return (
    <section aria-label="보유 코인" className="panel min-w-0 overflow-x-auto px-[26px] pt-[22px] pb-2">
      <table className="w-full min-w-[640px]">
        <thead>
          <tr>
            {COLUMNS.map(({ key, label, width }) => (
              <th
                key={key}
                scope="col"
                aria-sort={key !== sortKey ? undefined : sortDir === "asc" ? "ascending" : "descending"}
                className={cn("pb-2 text-[12.5px]", width)}
              >
                <SortHeader column={key} label={label} className={cn(key !== "name" && "ml-auto")} {...sort} />
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {sorted.map((h) => (
            <tr key={h.coinSymbol}>
              <th scope="row" className="h-20 border-t border-divider text-left">
                <span className="flex items-center gap-[11px]">
                  <CoinIcon symbol={h.coinSymbol} size={36} tone={tones.get(h.coinSymbol)} />
                  <span className="text-[15px] leading-[1.3] font-bold">
                    {h.coinName}
                    <span className="block text-[12.5px] font-medium text-subtle-foreground">{h.coinSymbol}</span>
                  </span>
                </span>
              </th>
              <td className={cn(cell, "font-medium text-muted-foreground")}>{formatQuantity(h.quantity)}</td>
              <td className={cn(cell, "font-medium text-muted-foreground")}>
                {formatPrice(h.avgBuyPrice, baseCurrency)}
              </td>
              <td className={cn(cell, "font-semibold")}>{formatPrice(h.currentPrice, baseCurrency)}</td>
              <td className={cn(cell, "font-bold")}>{formatCurrencyCompact(h.evalAmount, baseCurrency)}</td>
              <td className={cn(cell, "font-bold")}>
                <ProfitText value={h.profitLoss} baseCurrency={baseCurrency}>
                  {formatProfitCompact(h.profitLoss, baseCurrency)}
                </ProfitText>
              </td>
              <td className={cell}>
                <ChangeRateBadge rate={h.profitRate} className="px-2 text-[13.5px]" />
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </section>
  );
}
