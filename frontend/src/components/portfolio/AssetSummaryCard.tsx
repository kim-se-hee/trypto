import coinStacks from "@/assets/images/coin-stacks.webp";
import { ChangeRateBadge } from "@/components/market/ChangeRateBadge";
import { ProfitText } from "@/components/portfolio/ProfitText";
import { formatChangeRate, formatCurrency, formatCurrencyCompact, formatProfit } from "@/lib/formatters";
import { summarize } from "@/lib/portfolio";
import type { Portfolio } from "@/lib/types/portfolio";

interface AssetSummaryCardProps {
  portfolio: Portfolio;
  /** 좁은 화면. 그림을 빼고 금액을 세로로 늘어놓는다. */
  compact?: boolean;
}

export function AssetSummaryCard({ portfolio, compact = false }: AssetSummaryCardProps) {
  const { baseCurrency, cash } = portfolio;
  const summary = summarize(portfolio);
  const money = (value: number) => formatCurrency(value, baseCurrency);

  const totalAsset = (
    <>
      {formatCurrencyCompact(summary.totalAsset, baseCurrency)}
      {baseCurrency === "KRW" && <span className="ml-[3px] text-[.5em] tracking-normal md:ml-1">원</span>}
    </>
  );

  const amounts = [
    { label: "총평가", value: money(summary.evalAmount) },
    { label: "총매수", value: money(summary.buyAmount) },
    { label: `보유 ${baseCurrency}`, value: money(cash) },
  ];

  if (compact) {
    return (
      <section aria-label="자산 요약" className="panel px-[18px] pt-[18px] pb-4">
        <h2 className="text-[14.5px] leading-normal font-semibold text-muted-foreground">총 보유자산</h2>
        <p className="mt-0.5 font-display text-[clamp(26px,9.2vw,36px)] leading-[1.2] tracking-[-0.02em] whitespace-nowrap">
          {totalAsset}
        </p>
        <p className="mt-[5px] flex flex-wrap items-center gap-2 text-[15.5px] font-bold">
          <ProfitText value={summary.profitLoss} baseCurrency={baseCurrency}>
            {formatProfit(summary.profitLoss, baseCurrency)}
          </ProfitText>
          <ChangeRateBadge rate={summary.profitRate} className="px-2 text-[13.5px]" />
        </p>
        <dl className="mt-3.5 grid gap-[7px] border-t border-divider pt-[13px]">
          {amounts.map(({ label, value }) => (
            <div key={label} className="flex items-baseline justify-between gap-2.5">
              <dt className="text-[13.5px] font-medium text-muted-foreground">{label}</dt>
              <dd className="text-[14.5px] font-bold whitespace-nowrap">{value}</dd>
            </div>
          ))}
        </dl>
      </section>
    );
  }

  const chips = [
    {
      label: "평가손익",
      value: (
        <ProfitText value={summary.profitLoss} baseCurrency={baseCurrency}>
          {formatProfit(summary.profitLoss, baseCurrency)}
        </ProfitText>
      ),
    },
    {
      label: "수익률",
      value: (
        <ProfitText value={summary.profitLoss} baseCurrency={baseCurrency}>
          {formatChangeRate(summary.profitRate)}
        </ProfitText>
      ),
    },
    ...amounts,
  ];

  return (
    <section
      aria-label="자산 요약"
      className="relative mt-2 min-h-[230px] rounded-[30px] border border-b-4 border-outline-border bg-[linear-gradient(105deg,var(--primary-soft)_0%,var(--accent)_62%)] px-9 py-[30px]"
    >
      <h2 className="text-base font-bold text-muted-foreground">총 보유자산</h2>
      <p className="mt-0.5 mb-[18px] font-display text-[clamp(38px,4.4vw,62px)] leading-[1.15] tracking-[-0.03em] whitespace-nowrap">
        {totalAsset}
      </p>
      <dl className="flex max-w-[860px] flex-wrap gap-2.5">
        {chips.map(({ label, value }) => (
          <div key={label} className="rounded-[18px] border border-border bg-card px-[18px] pt-[11px] pb-3">
            <dt className="text-[12.5px] leading-normal font-semibold text-muted-foreground">{label}</dt>
            <dd className="text-[19px] leading-normal font-bold tracking-[-0.01em] whitespace-nowrap">{value}</dd>
          </div>
        ))}
      </dl>
      <img
        src={coinStacks}
        alt=""
        width={338}
        height={256}
        className="pointer-events-none absolute right-[34px] -bottom-3.5 h-[256px] w-[338px] object-contain max-[1240px]:hidden"
      />
    </section>
  );
}
