import { Eye, EyeOff } from "lucide-react";
import { formatCurrency, formatCurrencyCompact } from "@/lib/formatters";
import type { Wallet } from "@/lib/types/wallet";
import { totalAssetOf } from "@/lib/wallet";
import { cn } from "@/lib/utils";

interface WalletSummaryCardProps {
  wallet: Wallet;
  exchangeName: string;
  isAmountVisible: boolean;
  onToggleAmount: () => void;
  /** 좁은 화면. 잔고를 금액 아래에 세로로 늘어놓는다. */
  compact?: boolean;
}

const HIDDEN = "••••••••";

export function WalletSummaryCard({
  wallet,
  exchangeName,
  isAmountVisible,
  onToggleAmount,
  compact = false,
}: WalletSummaryCardProps) {
  const { baseCurrency, cash } = wallet;
  const EyeIcon = isAmountVisible ? Eye : EyeOff;

  const balances = [
    { label: `보유 ${baseCurrency}`, value: cash.available + cash.locked },
    { label: "사용 가능", value: cash.available },
    { label: "잠금", value: cash.locked },
  ].map(({ label, value }) => ({ label, text: isAmountVisible ? formatCurrency(value, baseCurrency) : HIDDEN }));

  return (
    <section
      aria-label="지갑 요약"
      className={cn(
        "panel",
        compact
          ? "px-[18px] pt-[18px] pb-4"
          : "flex flex-wrap items-center justify-between gap-x-6 gap-y-4 px-[26px] pt-[22px] pb-6",
      )}
    >
      <div className="min-w-0">
        <div className="flex h-[23px] items-center gap-0.5">
          <h2 className={cn("font-semibold text-muted-foreground", compact ? "text-[14.5px]" : "text-[15.5px]")}>
            {exchangeName} 총 자산
          </h2>
          <button
            type="button"
            onClick={onToggleAmount}
            aria-label={isAmountVisible ? "금액 숨기기" : "금액 보이기"}
            className="pressable flex size-11 items-center justify-center rounded-full text-muted-foreground"
          >
            <EyeIcon className="size-[19px]" strokeWidth={2.4} />
          </button>
        </div>
        <p
          className={cn(
            "font-display tracking-[-0.02em] whitespace-nowrap",
            compact ? "mt-0.5 text-[clamp(26px,9.2vw,36px)]" : "text-[46px]",
            "leading-[1.2]",
          )}
        >
          {isAmountVisible ? (
            <>
              {formatCurrencyCompact(totalAssetOf(wallet), baseCurrency)}
              {baseCurrency === "KRW" && <span className="ml-[3px] text-[.5em] tracking-normal">원</span>}
            </>
          ) : (
            HIDDEN
          )}
        </p>
      </div>

      {compact ? (
        <dl className="mt-3.5 grid gap-1.5 border-t border-divider pt-[13px]">
          {balances.map(({ label, text }) => (
            <div key={label} className="flex items-baseline justify-between gap-2.5">
              <dt className="text-[13.5px] font-medium text-muted-foreground">{label}</dt>
              <dd className="text-[14.5px] font-bold whitespace-nowrap">{text}</dd>
            </div>
          ))}
        </dl>
      ) : (
        <dl className="flex flex-wrap gap-2.5">
          {balances.map(({ label, text }) => (
            <div key={label} className="rounded-[18px] bg-muted px-5 pt-3 pb-[13px]">
              <dt className="text-[12.5px] leading-normal font-semibold text-muted-foreground">{label}</dt>
              <dd className="text-[19px] leading-normal font-bold tracking-[-0.01em] whitespace-nowrap">{text}</dd>
            </div>
          ))}
        </dl>
      )}
    </section>
  );
}
