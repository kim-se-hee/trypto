import { formatProfitPercent, roundPercent } from "@/lib/formatters";
import { cn } from "@/lib/utils";

interface ProfitRateTextProps {
  /** 퍼센트 값 그대로. 12.34 는 +12.34% 다. */
  percent: number;
  className?: string;
}

/** 올랐으면 초록, 내렸으면 빨강으로 적는 수익률. */
export function ProfitRateText({ percent, className }: ProfitRateTextProps) {
  const shown = roundPercent(percent);

  return (
    <span className={cn(shown > 0 && "text-positive", shown < 0 && "text-negative", className)}>
      {formatProfitPercent(percent)}
    </span>
  );
}
