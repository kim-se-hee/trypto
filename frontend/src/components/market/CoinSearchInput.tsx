import { Search, X } from "lucide-react";
import { cn } from "@/lib/utils";

interface CoinSearchInputProps {
  value: string;
  onChange: (value: string) => void;
  placeholder?: string;
  className?: string;
}

export function CoinSearchInput({
  value,
  onChange,
  placeholder = "이름, 심볼, 초성",
  className,
}: CoinSearchInputProps) {
  return (
    <div className={cn("relative min-w-0 flex-1", className)}>
      <Search className="pointer-events-none absolute left-3.5 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" strokeWidth={2.6} />
      <input
        type="text"
        aria-label="코인 검색"
        placeholder={placeholder}
        value={value}
        onChange={(e) => onChange(e.target.value)}
        onKeyDown={(e) => {
          if (e.key === "Escape") onChange("");
        }}
        className="h-[46px] w-full rounded-[15px] border border-input bg-muted pr-9 pl-[38px] font-medium text-foreground outline-none transition-colors placeholder:text-subtle-foreground focus:border-ring md:h-[42px] md:text-sm"
      />
      {value && (
        <button
          type="button"
          onClick={() => onChange("")}
          aria-label="검색어 지우기"
          className="absolute right-2.5 top-1/2 flex h-6 w-6 -translate-y-1/2 items-center justify-center rounded-full text-muted-foreground transition-colors hover:bg-secondary hover:text-foreground"
        >
          <X className="h-3.5 w-3.5" />
        </button>
      )}
    </div>
  );
}
