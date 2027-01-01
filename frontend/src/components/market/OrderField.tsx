import { useId, type ReactNode } from "react";
import { cn } from "@/lib/utils";

interface OrderFieldProps {
  label: string;
  value: string;
  onChange?: (value: string) => void;
  /** 값 뒤에 붙는 단위나 버튼 */
  suffix: ReactNode;
  readOnly?: boolean;
  className?: string;
  inputClassName?: string;
}

/** 이름이 왼쪽, 값이 오른쪽에 있는 한 줄 입력칸. 주문과 긴급 자금 투입에 쓴다. */
export function OrderField({
  label,
  value,
  onChange,
  suffix,
  readOnly = false,
  className,
  inputClassName,
}: OrderFieldProps) {
  const id = useId();

  return (
    <div
      className={cn(
        "flex h-[50px] items-center rounded-[17px] border border-input bg-muted pr-4 pl-4 transition-colors focus-within:border-ring",
        className,
      )}
    >
      <label htmlFor={id} className="shrink-0 text-[13px] font-semibold text-muted-foreground">
        {label}
      </label>
      <input
        id={id}
        value={value}
        onChange={(event) => onChange?.(event.target.value)}
        readOnly={readOnly}
        placeholder="0"
        inputMode="decimal"
        autoComplete="off"
        className={cn(
          "h-full w-0 min-w-0 flex-1 bg-transparent px-2 text-right text-base font-bold outline-none placeholder:text-subtle-foreground",
          readOnly && "text-muted-foreground",
          inputClassName,
        )}
      />
      {typeof suffix === "string" ? (
        <span className="shrink-0 text-[13px] font-semibold text-subtle-foreground">{suffix}</span>
      ) : (
        suffix
      )}
    </div>
  );
}
