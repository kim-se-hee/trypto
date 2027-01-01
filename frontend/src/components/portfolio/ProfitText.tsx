import type { ReactNode } from "react";
import { roundToDisplay } from "@/lib/formatters";
import { cn } from "@/lib/utils";

interface ProfitTextProps {
  /** 색을 정하는 손익 금액 */
  value: number;
  baseCurrency: string;
  children: ReactNode;
  className?: string;
}

/** 벌었으면 초록, 잃었으면 빨강으로 적는 글자. */
export function ProfitText({ value, baseCurrency, children, className }: ProfitTextProps) {
  const shown = roundToDisplay(value, baseCurrency);

  return (
    <span className={cn(shown > 0 && "text-positive", shown < 0 && "text-negative", className)}>{children}</span>
  );
}
