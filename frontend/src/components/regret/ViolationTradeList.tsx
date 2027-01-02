import { useState } from "react";
import { ProfitText } from "@/components/portfolio/ProfitText";
import { CoinIcon } from "@/components/ui/CoinIcon";
import { SegmentedControl } from "@/components/ui/segmented-control";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { formatProfit, roundToDisplay, withSign } from "@/lib/formatters";
import { formatMonthDay } from "@/lib/regret-chart";
import { RULE_LABELS, type ExchangeFilter, type ViolationFilter, type ViolationTrade } from "@/lib/types/regret";

interface ViolationTradeListProps {
  trades: ViolationTrade[];
  /** 좁은 화면. 표 대신 두 줄짜리 목록으로 보여 준다. */
  compact?: boolean;
}

// 화면에 0원으로 적히는 거래는 잃은 것이 아니다.
const FILTERS: { value: ViolationFilter; label: string; matches: (trade: ViolationTrade) => boolean }[] = [
  { value: "ALL", label: "전체", matches: () => true },
  { value: "LOSS", label: "손실", matches: (trade) => roundToDisplay(trade.totalLossAmount, trade.currency) > 0 },
  { value: "PROFIT", label: "수익", matches: (trade) => roundToDisplay(trade.totalLossAmount, trade.currency) <= 0 },
];

export function ViolationTradeList({ trades, compact = false }: ViolationTradeListProps) {
  const [filter, setFilter] = useState<ViolationFilter>("ALL");
  const [exchange, setExchange] = useState<ExchangeFilter>("ALL");

  const exchanges = [...new Map(trades.map(({ exchangeId, exchangeName }) => [exchangeId, exchangeName]))].sort(
    ([a], [b]) => a - b,
  );
  const inExchange = trades.filter((trade) => exchange === "ALL" || trade.exchangeId === exchange);
  const shown = inExchange
    .filter(FILTERS.find(({ value }) => value === filter)!.matches)
    .sort((a, b) => b.occurredAt.localeCompare(a.occurredAt));

  return (
    <section
      aria-labelledby="violation-trades"
      className="panel min-w-0 self-start px-[18px] pt-[18px] pb-1.5 md:px-[26px] md:pt-6 md:pb-2.5"
    >
      <div className="mb-3.5 flex flex-wrap items-center justify-between gap-2.5">
        <h2 id="violation-trades" className="font-display text-[22px] leading-[1.3] max-md:w-full">
          규칙 위반 거래
        </h2>
        <div className="flex flex-wrap items-center justify-between gap-2 max-md:w-full">
          {exchanges.length > 1 && (
            <Select
              value={String(exchange)}
              onValueChange={(value) => setExchange(value === "ALL" ? "ALL" : Number(value))}
            >
              <SelectTrigger
                aria-label="지갑"
                className="min-w-[112px] rounded-[18px] bg-card px-3.5 text-[13.5px] font-bold focus-visible:ring-[3px] focus-visible:ring-ring data-[size=default]:h-[46px] md:min-w-[120px] md:data-[size=default]:h-[42px]"
              >
                <SelectValue />
              </SelectTrigger>
              <SelectContent position="popper" align="start">
                <SelectItem value="ALL">모든 지갑</SelectItem>
                {exchanges.map(([id, name]) => (
                  <SelectItem key={id} value={String(id)}>
                    {name}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          )}
          <SegmentedControl
            label="손익"
            size="sm"
            itemClassName={compact ? "h-[38px] px-[9px]" : "px-3 text-[13.5px]"}
            items={FILTERS.map(({ value, label, matches }) => ({
              value,
              label: `${label} ${inExchange.filter(matches).length}`,
            }))}
            value={filter}
            onChange={setFilter}
          />
        </div>
      </div>
      {shown.length === 0 ? (
        <p className="border-t border-divider pt-[38px] pb-[34px] text-center text-sm font-medium text-muted-foreground">
          해당 조건의 위반 거래가 없습니다.
        </p>
      ) : compact ? (
        <TradeCards trades={shown} />
      ) : (
        <TradeTable trades={shown} />
      )}
    </section>
  );
}

function TradeTable({ trades }: { trades: ViolationTrade[] }) {
  return (
    <div className="overflow-x-auto">
      <table className="w-full min-w-[460px] table-fixed text-left text-sm font-medium">
        <colgroup>
          <col className="w-[13%]" />
          <col className="w-[22%]" />
          <col className="w-[18%]" />
          <col className="w-[25%]" />
          <col className="w-[22%]" />
        </colgroup>
        <thead className="text-[12.5px] text-muted-foreground [&_th]:pb-2.5 [&_th]:font-semibold">
          <tr>
            <th>날짜</th>
            <th>코인</th>
            <th>지갑</th>
            <th>어긴 원칙</th>
            <th className="text-right">손익</th>
          </tr>
        </thead>
        <tbody>
          {trades.map((trade) => (
            <tr key={trade.id} className="h-[53px] border-t border-divider text-muted-foreground [&_td]:py-2">
              <td>{formatMonthDay(trade.occurredAt)}</td>
              <td>
                <span className="flex items-center gap-2.5 pr-2">
                  <CoinIcon symbol={trade.coinSymbol} size={28} />
                  <span className="truncate text-[15px] font-bold text-foreground">{trade.coinSymbol}</span>
                </span>
              </td>
              <td>{trade.exchangeName}</td>
              <td className="text-[13.5px]">
                <BrokenRules trade={trade} />
              </td>
              <td className="text-right text-[15px] font-bold whitespace-nowrap">
                <LossText loss={trade.totalLossAmount} currency={trade.currency} />
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function TradeCards({ trades }: { trades: ViolationTrade[] }) {
  return (
    <ul>
      {trades.map((trade) => (
        <li
          key={trade.id}
          className="grid min-h-[63px] grid-cols-[28px_minmax(0,1fr)_auto] items-center gap-x-[11px] border-t border-divider py-2"
        >
          <CoinIcon symbol={trade.coinSymbol} size={28} />
          <span className="min-w-0">
            <span className="block truncate text-[15px] leading-[1.35] font-bold">{trade.coinSymbol}</span>
            <span className="block text-[12.5px] leading-normal font-medium text-subtle-foreground">
              {formatMonthDay(trade.occurredAt)} {trade.exchangeName}
            </span>
          </span>
          <span className="text-right whitespace-nowrap">
            <span className="block text-[15px] leading-[1.35] font-bold">
              <LossText loss={trade.totalLossAmount} currency={trade.currency} />
            </span>
            <span className="block text-[12.5px] leading-normal font-medium text-muted-foreground">
              <BrokenRules trade={trade} />
            </span>
          </span>
        </li>
      ))}
    </ul>
  );
}

/** 한 거래에서 어긴 원칙. 둘 이상이면 각각 얼마를 잃었는지 함께 적는다. */
function BrokenRules({ trade }: { trade: ViolationTrade }) {
  const { violatedRules, currency } = trade;
  if (violatedRules.length === 1) return RULE_LABELS[violatedRules[0].ruleType];

  return violatedRules.map(({ ruleType, lossAmount }) => (
    <span key={ruleType} className="block">
      {RULE_LABELS[ruleType]} <span className="whitespace-nowrap">{formatLoss(lossAmount, currency)}</span>
    </span>
  ));
}

function LossText({ loss, currency }: { loss: number; currency: string }) {
  return (
    <ProfitText value={-loss} baseCurrency={currency}>
      {formatLoss(loss, currency)}
    </ProfitText>
  );
}

/** 위반 손실은 양수가 손해다. 손익으로 뒤집어 적는다. −34,600원 · −12.43 USDT */
function formatLoss(loss: number, currency: string): string {
  if (currency === "KRW") return formatProfit(-loss, currency);
  const shown = roundToDisplay(-loss, currency);
  const amount = Math.abs(shown).toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  return withSign(shown, `${amount} ${currency}`);
}
