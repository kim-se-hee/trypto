import { formatChangeRate } from "@/lib/formatters";
import { cn } from "@/lib/utils";

interface ChangeRateBadgeProps {
  rate: number;
  className?: string;
}

export function ChangeRateBadge({ rate, className }: ChangeRateBadgeProps) {
  return (
    <span
      className={cn(
        "inline-block rounded-full px-[7px] py-[3px] text-[12.5px] leading-[1.45] font-bold whitespace-nowrap",
        rate > 0 && "bg-positive-soft text-positive",
        rate < 0 && "bg-negative-soft text-negative",
        rate === 0 && "bg-muted text-muted-foreground",
        className,
      )}
    >
      {formatChangeRate(rate)}
    </span>
  );
}
