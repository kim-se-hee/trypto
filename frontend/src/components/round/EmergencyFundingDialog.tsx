import { useState } from "react";
import { OrderField } from "@/components/market/OrderField";
import { Parachute } from "@/components/round/Parachute";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogTitle } from "@/components/ui/dialog";
import { SegmentedControl } from "@/components/ui/segmented-control";
import { EXCHANGES } from "@/lib/types/coins";
import type { InvestmentRound } from "@/lib/types/round";
import { cn } from "@/lib/utils";

interface EmergencyFundingDialogProps {
  round: InvestmentRound;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onCharge: (exchangeId: number, amount: number) => Promise<boolean>;
}

const PRESET_RATIOS = [0.25, 0.5, 1];

/** 250000 → 25만. 만 단위로 떨어지지 않으면 숫자를 그대로 적는다. */
function formatPreset(value: number): string {
  return value % 10_000 === 0 ? `${(value / 10_000).toLocaleString("ko-KR")}만` : value.toLocaleString("ko-KR");
}

export function EmergencyFundingDialog({ round, open, onOpenChange, onCharge }: EmergencyFundingDialogProps) {
  const [exchangeKey, setExchangeKey] = useState(EXCHANGES[0].key);
  const [amount, setAmount] = useState(0);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [hasFailed, setHasFailed] = useState(false);

  const exchange = EXCHANGES.find((item) => item.key === exchangeKey) ?? EXCHANGES[0];
  const isUsdt = exchange.baseCurrency === "USDT";
  const limit = round.emergencyFundingLimit;
  const limitText = `1회 상한 ${limit.toLocaleString("ko-KR")}원`;
  // 상한은 원화 기준이다. USDT 는 투입 시점 시세로 서버가 환산해 확인하므로 여기서 막지 않는다.
  const isOverLimit = !isUsdt && amount > limit;

  function handleOpenChange(nextOpen: boolean) {
    if (!nextOpen) {
      setExchangeKey(EXCHANGES[0].key);
      setAmount(0);
      setHasFailed(false);
    }
    onOpenChange(nextOpen);
  }

  function changeAmount(next: number) {
    setAmount(next);
    setHasFailed(false);
  }

  async function handleConfirm() {
    setIsSubmitting(true);
    const succeeded = await onCharge(exchange.id, amount);
    setIsSubmitting(false);
    if (succeeded) handleOpenChange(false);
    else setHasFailed(true);
  }

  return (
    <Dialog open={open} onOpenChange={handleOpenChange}>
      {/* 낙하산이 창 위로 삐져나온다. 세로가 아주 짧은 화면에서만 창 안에서 스크롤한다. */}
      <DialogContent showCloseButton={false} className="gap-0 [@media(min-height:560px)]:overflow-visible">
        <div className="pointer-events-none absolute -top-[62px] right-2.5 animate-float motion-reduce:animate-none sm:-top-[66px] sm:right-4">
          <Parachute className="h-[153px] w-[118px] sm:h-[171px] sm:w-[132px]" />
        </div>

        <DialogTitle>긴급 자금 투입</DialogTitle>
        <DialogDescription className="mt-1.5 mr-[130px] mb-[22px] leading-[1.55] font-medium">
          {limitText}
          <br />
          {round.emergencyChargeCount}회 남음
        </DialogDescription>

        <p className="mx-0.5 mb-2 text-sm font-semibold text-muted-foreground">투입할 거래소</p>
        <SegmentedControl
          label="투입할 거래소"
          fullWidth
          size="sm"
          itemClassName="h-[42px] text-[15.5px]"
          items={EXCHANGES.map(({ key, name }) => ({ value: key, label: name }))}
          value={exchangeKey}
          onChange={(key) => {
            setExchangeKey(key);
            changeAmount(0);
          }}
        />

        <div className="mt-3 grid gap-[9px]">
          <OrderField
            label="금액"
            value={amount > 0 ? amount.toLocaleString("ko-KR") : ""}
            onChange={(text) => changeAmount(Number(text.replace(/[^0-9]/g, "")))}
            suffix={isUsdt ? "USDT" : "원"}
            className="h-14"
            inputClassName="text-xl"
          />

          {!isUsdt && (
            <div className="grid grid-cols-3 gap-1.5">
              {PRESET_RATIOS.map((ratio) => {
                const value = Math.floor(limit * ratio);
                const isActive = amount === value;
                return (
                  <button
                    key={ratio}
                    type="button"
                    aria-pressed={isActive}
                    onClick={() => changeAmount(value)}
                    className={cn(
                      "pressable h-10 rounded-xl text-sm font-bold whitespace-nowrap",
                      isActive
                        ? "bg-accent text-accent-foreground ring-2 ring-link ring-inset"
                        : "bg-primary-soft text-primary-soft-foreground",
                    )}
                  >
                    {formatPreset(value)}
                  </button>
                );
              })}
            </div>
          )}

          {isUsdt && (
            <p className="mx-1 text-sm leading-[1.55] font-medium text-pretty text-muted-foreground">
              투입 시점의 시세로 환산한 원화가 1회 상한을 넘으면 투입할 수 없습니다.
            </p>
          )}

          {(isOverLimit || hasFailed) && (
            <p role="alert" className="mx-1 text-sm font-bold text-negative">
              {isOverLimit ? `${limitText}을 넘을 수 없습니다.` : "긴급 자금을 투입하지 못했습니다."}
            </p>
          )}
        </div>

        <DialogFooter className="mt-6">
          <Button variant="ghost" onClick={() => handleOpenChange(false)}>
            닫기
          </Button>
          <Button
            variant="highlight"
            onClick={() => void handleConfirm()}
            disabled={isSubmitting || amount <= 0 || isOverLimit}
          >
            투입하기
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
