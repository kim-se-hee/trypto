import { cva, type VariantProps } from "class-variance-authority";
import { cn } from "@/lib/utils";

export type SegmentTone = "plain" | "brand" | "primary" | "destructive";

export interface SegmentItem<T extends string> {
  value: T;
  label: string;
  /** 골랐을 때의 색. 매수(primary)와 매도(destructive)처럼 칸마다 다를 때만 준다. */
  tone?: SegmentTone;
}

const trackVariants = cva("no-scrollbar max-w-full gap-0.5 overflow-x-auto border border-input bg-muted p-1", {
  variants: {
    size: {
      xs: "rounded-[17px]",
      sm: "rounded-[19px]",
      default: "rounded-[22px]",
      lg: "rounded-[22px]",
    },
    fullWidth: {
      true: "grid auto-cols-fr grid-flow-col",
      false: "inline-flex w-fit",
    },
  },
  defaultVariants: { size: "default", fullWidth: false },
});

const itemVariants = cva("pressable shrink-0 whitespace-nowrap outline-none focus-visible:ring-[3px] focus-visible:ring-ring focus-visible:ring-inset", {
  variants: {
    size: {
      xs: "h-8 rounded-[13px] px-[13px] text-[13px]",
      sm: "h-[34px] rounded-[14px] px-3.5 text-[13px]",
      default: "h-9 rounded-[17px] px-5 text-base",
      lg: "h-11 rounded-[17px] px-5 text-base",
    },
  },
  defaultVariants: { size: "default" },
});

const ACTIVE_TONE: Record<SegmentTone, string> = {
  plain: "bg-segment text-link shadow-[inset_0_-2px_0_var(--segment-edge)]",
  brand: "bg-brand text-brand-foreground shadow-[inset_0_-2px_0_var(--brand-edge)]",
  primary: "bg-primary text-primary-foreground shadow-[inset_0_-2px_0_var(--primary-edge)]",
  destructive: "bg-destructive text-destructive-foreground shadow-[inset_0_-2px_0_var(--destructive-edge)]",
};

interface SegmentedControlProps<T extends string> extends VariantProps<typeof trackVariants> {
  label: string;
  items: SegmentItem<T>[];
  value: T;
  onChange: (value: T) => void;
  tone?: SegmentTone;
  className?: string;
  itemClassName?: string;
}

/** 여러 개 중 하나를 고르는 알약 모양 전환. 거래소·기간·매수와 매도에 쓴다. */
export function SegmentedControl<T extends string>({
  label,
  items,
  value,
  onChange,
  tone = "plain",
  size,
  fullWidth,
  className,
  itemClassName,
}: SegmentedControlProps<T>) {
  return (
    <div role="group" aria-label={label} className={cn(trackVariants({ size, fullWidth }), className)}>
      {items.map((item) => {
        const isActive = item.value === value;
        return (
          <button
            key={item.value}
            type="button"
            aria-pressed={isActive}
            onClick={() => onChange(item.value)}
            className={cn(
              itemVariants({ size }),
              itemClassName,
              isActive ? cn("font-bold", ACTIVE_TONE[item.tone ?? tone]) : "font-semibold text-muted-foreground",
            )}
          >
            {item.label}
          </button>
        );
      })}
    </div>
  );
}
