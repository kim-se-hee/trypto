import { useEffect, useRef } from "react";
import { SegmentedControl } from "@/components/ui/segmented-control";
import type { TransferFilter, TransferHistory } from "@/hooks/useTransferHistory";
import type { TransferHistoryItem } from "@/lib/api/transfer-api";
import { withDirection } from "@/lib/hangul";
import { formatQuantityTrimmed } from "@/lib/order-format";
import { cn } from "@/lib/utils";

interface TransferHistoryPanelProps {
  history: TransferHistory;
  filter: TransferFilter;
  onFilterChange: (filter: TransferFilter) => void;
  /** 지갑 번호로 거래소 이름을 찾는다. */
  walletNames: ReadonlyMap<number, string>;
  compact?: boolean;
  className?: string;
}

const FILTERS: { value: TransferFilter; label: string }[] = [
  { value: "ALL", label: "전체" },
  { value: "DEPOSIT", label: "입금" },
  { value: "WITHDRAW", label: "출금" },
];

const EMPTY_MESSAGES: Record<TransferFilter, string> = {
  ALL: "이체 내역이 없습니다.",
  DEPOSIT: "입금한 내역이 없습니다.",
  WITHDRAW: "출금한 내역이 없습니다.",
};

/** 12월 21일 09:40 */
function formatTransferTime(iso: string): string {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return "-";
  const pad = (value: number) => String(value).padStart(2, "0");
  return `${date.getMonth() + 1}월 ${date.getDate()}일 ${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

function describe({ type, counterpartWalletId }: TransferHistoryItem, walletNames: ReadonlyMap<number, string>) {
  const isDeposit = type === "DEPOSIT";
  const name = walletNames.get(counterpartWalletId);
  if (!name) return isDeposit ? "입금" : "출금";
  return isDeposit ? `${name}에서 입금` : `${withDirection(name)} 출금`;
}

/** 목록 끝에 놓는다. 화면에 들어오면 다음 내역을 받는다. */
function LoadMoreTrigger({ onVisible }: { onVisible: () => void }) {
  const ref = useRef<HTMLLIElement>(null);

  useEffect(() => {
    const element = ref.current;
    if (!element) return;
    const observer = new IntersectionObserver(([entry]) => {
      if (entry.isIntersecting) onVisible();
    });
    observer.observe(element);
    return () => observer.disconnect();
  }, [onVisible]);

  return (
    <li ref={ref} className="border-t border-divider py-3.5 text-center text-[13px] font-medium text-muted-foreground">
      불러오는 중입니다.
    </li>
  );
}

export function TransferHistoryPanel({
  history,
  filter,
  onFilterChange,
  walletNames,
  compact = false,
  className,
}: TransferHistoryPanelProps) {
  const { items, isLoading, isFailed, hasNext, more, loadMore, retry } = history;

  const retryButton = (onClick: () => void) => (
    <button type="button" onClick={onClick} className="pressable h-11 px-2 font-bold text-link">
      다시 시도
    </button>
  );

  const renderList = () => {
    if (items.length === 0) {
      return (
        <div className="flex flex-col items-center border-t border-divider py-9 text-sm font-medium text-muted-foreground">
          <p>
            {isLoading
              ? "이체 내역을 불러오는 중입니다."
              : isFailed
                ? "이체 내역을 불러오지 못했습니다."
                : EMPTY_MESSAGES[filter]}
          </p>
          {isFailed && retryButton(retry)}
        </div>
      );
    }

    return (
      <ul className={cn(!compact && "min-h-0 overflow-y-auto max-[980px]:max-h-[420px]")}>
        {items.map((item) => {
          const isDeposit = item.type === "DEPOSIT";
          return (
            <li key={item.transferId} className="flex items-center justify-between gap-3 border-t border-divider py-[11px]">
              <span className="min-w-0 leading-[1.3]">
                <span className="block truncate text-[14.5px] font-semibold">{describe(item, walletNames)}</span>
                <span className="block text-[12.5px] font-medium text-subtle-foreground">
                  {formatTransferTime(item.createdAt)}
                </span>
              </span>
              <span className={cn("text-right text-[14.5px] font-bold", isDeposit && "text-positive")}>
                {isDeposit ? "+" : "\u2212"}
                {formatQuantityTrimmed(Number(item.amount))} {item.coinSymbol}
              </span>
            </li>
          );
        })}
        {hasNext &&
          (more === "failed" ? (
            <li className="flex flex-wrap items-center justify-center gap-x-1 border-t border-divider text-[13px] font-medium text-muted-foreground">
              내역을 더 불러오지 못했습니다. {retryButton(loadMore)}
            </li>
          ) : (
            <LoadMoreTrigger onVisible={loadMore} />
          ))}
      </ul>
    );
  };

  return (
    <section
      aria-label="이체 내역"
      className={cn("panel flex flex-col", compact ? "px-[18px] pt-3 pb-1.5" : "px-5 pt-3.5 pb-2", className)}
    >
      <div className={cn("flex shrink-0 items-center justify-between gap-2 pb-2.5", !compact && "-mr-1.5")}>
        <h2 className="text-[17px] leading-[1.2] font-extrabold">이체 내역</h2>
        <SegmentedControl<TransferFilter>
          label="이체 종류"
          size={compact ? "lg" : "default"}
          itemClassName={cn("px-[13px] text-[15px]", !compact && "rounded-[14px]")}
          className={compact ? undefined : "rounded-[19px]"}
          items={FILTERS}
          value={filter}
          onChange={onFilterChange}
        />
      </div>
      {renderList()}
    </section>
  );
}
