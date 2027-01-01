import { cn } from "@/lib/utils";

export type FilterType = "all" | "rising" | "falling";

interface FilterChipsProps {
  selected: FilterType;
  onSelect: (filter: FilterType) => void;
}

const FILTERS: { key: FilterType; label: string }[] = [
  { key: "all", label: "전체" },
  { key: "rising", label: "상승" },
  { key: "falling", label: "하락" },
];

export function FilterChips({ selected, onSelect }: FilterChipsProps) {
  return (
    <div className="flex gap-2">
      {FILTERS.map(({ key, label }) => (
        <button
          key={key}
          type="button"
          aria-pressed={selected === key}
          onClick={() => onSelect(key)}
          className={cn(
            "pressable h-10 rounded-xl px-4 text-sm font-bold",
            selected === key
              ? "bg-accent text-accent-foreground ring-2 ring-link ring-inset"
              : "bg-muted text-muted-foreground",
          )}
        >
          {label}
        </button>
      ))}
    </div>
  );
}
