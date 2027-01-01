import { useState } from "react";
import { EmergencyFundingDialog } from "@/components/round/EmergencyFundingDialog";
import { Parachute } from "@/components/round/Parachute";
import { Button } from "@/components/ui/button";
import type { InvestmentRound } from "@/lib/types/round";
import { cn } from "@/lib/utils";

interface EmergencyFundingCardProps {
  round: InvestmentRound;
  onCharge: (exchangeId: number, amount: number) => Promise<boolean>;
  /** 좁은 화면. 한 줄로 납작하게 놓는다. */
  compact?: boolean;
  className?: string;
}

export function EmergencyFundingCard({ round, onCharge, compact = false, className }: EmergencyFundingCardProps) {
  const [open, setOpen] = useState(false);
  const limit = `1회 상한 ${round.emergencyFundingLimit.toLocaleString("ko-KR")}원`;
  const remaining = `${round.emergencyChargeCount}회 남음`;

  const button = (
    <Button
      variant="highlight"
      className="h-11 rounded-2xl px-5 text-[15px]"
      disabled={round.emergencyChargeCount <= 0}
      onClick={() => setOpen(true)}
    >
      투입하기
    </Button>
  );

  return (
    <section
      aria-label="긴급 자금 투입"
      className={cn(
        "relative border border-b-4 border-highlight-border bg-highlight-soft",
        compact ? "flex items-center gap-2.5 rounded-[22px] py-[9px] pr-3 pl-2.5" : "min-h-[186px] rounded-3xl px-[18px] pt-[18px] pb-4",
        className,
      )}
    >
      {compact ? (
        <>
          <Parachute className="h-[50px] w-[39px] shrink-0 max-[339px]:hidden" />
          <div className="min-w-0 flex-1">
            <h2 className="font-display text-base leading-[1.3]">긴급 자금 투입</h2>
            <p className="mt-px break-keep text-[12.5px] leading-[1.4] font-medium tracking-[-0.02em] text-muted-foreground">
              {limit}, {remaining}
            </p>
          </div>
          {button}
        </>
      ) : (
        <>
          <div className="pointer-events-none absolute -top-[58px] right-1.5 animate-float motion-reduce:animate-none">
            <Parachute className="h-[184px] w-[142px]" />
          </div>
          <h2 className="font-display text-xl leading-tight">
            긴급 자금
            <br />
            투입
          </h2>
          <p className="mt-2 mb-3.5 text-[13px] leading-normal font-medium text-muted-foreground">
            {limit}
            <br />
            {remaining}
          </p>
          {button}
        </>
      )}

      <EmergencyFundingDialog round={round} open={open} onOpenChange={setOpen} onCharge={onCharge} />
    </section>
  );
}
