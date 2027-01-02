import { formatChangeRate, roundPercent } from "@/lib/formatters";
import { cn } from "@/lib/utils";

interface ChangeRateBadgeProps {
  rate: number;
  className?: string;
}

export function ChangeRateBadge({ rate, className }: ChangeRateBadgeProps) {
  const shown = roundPercent(rate * 100);

  return (
    <span
      className={cn(
        "inline-block rounded-full px-[7px] py-[3px] text-[12.5px] leading-[1.45] font-bold whitespace-nowrap",
        shown > 0 && "bg-positive-soft text-positive",
        shown < 0 && "bg-negative-soft text-negative",
        shown === 0 && "bg-muted text-muted-foreground",
        className,
      )}
    >
      {formatChangeRate(rate)}
    </span>
  );
}
