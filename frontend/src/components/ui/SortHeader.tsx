import { SortIcon } from "@/components/ui/SortIcon";
import type { SortDir } from "@/hooks/useSort";
import { cn } from "@/lib/utils";

interface SortHeaderProps<K extends string> {
  column: K;
  label: string;
  sortKey: K | null;
  sortDir: SortDir;
  onSort: (key: K) => void;
  className?: string;
}

/** 누르면 그 칸으로 정렬하는 표 제목. */
export function SortHeader<K extends string>({
  column,
  label,
  sortKey,
  sortDir,
  onSort,
  className,
}: SortHeaderProps<K>) {
  const isActive = column === sortKey;

  return (
    <button
      type="button"
      onClick={() => onSort(column)}
      className={cn(
        "flex items-center font-semibold whitespace-nowrap text-subtle-foreground hover:text-foreground",
        isActive && "text-foreground",
        className,
      )}
    >
      <span className="relative">
        {label}
        {/* 화살표는 글자 밖에 띄워 제목과 아래 숫자의 끝을 맞춘다 */}
        {isActive && (
          <span className="absolute top-1/2 left-full -translate-y-1/2 [&>svg]:size-2.5">
            <SortIcon column={column} activeColumn={sortKey} direction={sortDir} />
          </span>
        )}
      </span>
    </button>
  );
}
