import { memo, type CSSProperties, type ReactNode, type RefObject } from "react";
import { ChangeRateBadge } from "@/components/market/ChangeRateBadge";
import { CoinIcon } from "@/components/ui/CoinIcon";
import { SortIcon } from "@/components/ui/SortIcon";
import { usePriceFlash } from "@/hooks/usePriceFlash";
import type { SortDir } from "@/hooks/useSort";
import { useVirtualList, virtualRowStyle } from "@/hooks/useVirtualList";
import { formatPrice, formatVolume } from "@/lib/formatters";
import type { CoinData } from "@/lib/types/coins";
import { cn } from "@/lib/utils";

export type CoinSortKey = "name" | "price" | "change" | "volume";

interface CoinTableProps {
  /** 이미 정렬을 마친 목록. 차트의 기본 코인도 같은 정렬을 따라야 하므로 정렬은 페이지가 쥔다. */
  coins: CoinData[];
  baseCurrency: string;
  sortKey: CoinSortKey | null;
  sortDir: SortDir;
  onSort: (key: CoinSortKey) => void;
  selectedSymbol: string | null;
  onSelect: (symbol: string) => void;
  /** 보여 줄 코인이 없을 때 목록 자리에 넣을 안내 */
  emptyNotice: ReactNode;
  /** 좁은 화면. 손가락으로 누르기 좋게 줄을 높인다. */
  compact?: boolean;
  /** 코인 상세에 다녀와도 보던 자리에서 이어지도록 스크롤 위치를 담아 둘 곳 */
  scrollOffsetRef: RefObject<number>;
}

// 가상화는 행 높이를 미리 알아야 스크롤 높이를 계산할 수 있다. 행은 높이를 고정한다.
const ROW_HEIGHT = 49;
const COMPACT_ROW_HEIGHT = 57;

const GRID = "grid grid-cols-[37fr_24fr_22fr_17fr] items-center px-2.5";
const COMPACT_GRID = "grid grid-cols-[33fr_25fr_25fr_17fr] items-center px-2.5";

const COLUMNS: { key: CoinSortKey; label: string }[] = [
  { key: "name", label: "코인" },
  { key: "price", label: "현재가" },
  { key: "change", label: "전일대비" },
  { key: "volume", label: "거래대금" },
];

interface CoinRowProps {
  coin: CoinData;
  baseCurrency: string;
  isSelected: boolean;
  compact: boolean;
  style: CSSProperties;
  onSelect: (symbol: string) => void;
}

const CoinRow = memo(function CoinRow({
  coin,
  baseCurrency,
  isSelected,
  compact,
  style,
  onSelect,
}: CoinRowProps) {
  const flash = usePriceFlash(coin.currentPrice, coin.tickedAt);
  const hasPrice = coin.currentPrice > 0;

  return (
    <button
      type="button"
      aria-current={isSelected || undefined}
      onClick={() => onSelect(coin.symbol)}
      style={style}
      className={cn(
        compact ? COMPACT_GRID : GRID,
        "rounded-2xl text-left outline-none focus-visible:ring-[3px] focus-visible:ring-ring focus-visible:ring-inset",
        isSelected ? "bg-accent" : "hover:bg-accent/50",
      )}
    >
      <span className="flex min-w-0 items-center gap-[9px]">
        {/* 아주 좁은 폰에서는 아이콘보다 이름이 보이는 게 낫다 */}
        <CoinIcon symbol={coin.symbol} size={compact ? 34 : 30} className="max-[339px]:hidden" />
        <span className="min-w-0 leading-tight">
          <span className="block truncate text-sm font-bold">{coin.name}</span>
          <span className="block truncate text-xs font-medium text-subtle-foreground">{coin.symbol}</span>
        </span>
      </span>

      <span className="relative text-right text-sm font-bold tracking-[-0.01em] whitespace-nowrap">
        {hasPrice ? formatPrice(coin.currentPrice, baseCurrency) : "-"}
        {flash && (
          // 글자색이나 배경을 건드리면 정작 읽어야 할 숫자가 흔들린다. 테두리만 잠깐 두른다.
          <span
            aria-hidden
            className={cn(
              "pointer-events-none absolute -inset-x-1 -inset-y-1.5 rounded-lg border",
              flash === "up" && "border-positive",
              flash === "down" && "border-negative",
              flash === "same" && "border-muted-foreground/40",
            )}
          />
        )}
      </span>

      <span className="text-right">{hasPrice ? <ChangeRateBadge rate={coin.changeRate} /> : "-"}</span>

      <span className="text-right text-[12.5px] font-medium whitespace-nowrap text-muted-foreground">
        {coin.volume > 0 ? formatVolume(coin.volume, baseCurrency) : "-"}
      </span>
    </button>
  );
});

export function CoinTable({
  coins,
  baseCurrency,
  sortKey,
  sortDir,
  onSort,
  selectedSymbol,
  onSelect,
  emptyNotice,
  compact = false,
  scrollOffsetRef,
}: CoinTableProps) {
  const rowHeight = compact ? COMPACT_ROW_HEIGHT : ROW_HEIGHT;
  const { scrollRef, virtualizer, scrollbarWidth } = useVirtualList({
    count: coins.length,
    rowHeight,
    initialOffset: () => scrollOffsetRef.current,
  });

  if (coins.length === 0) return emptyNotice;

  return (
    <>
      <div className={cn(compact ? COMPACT_GRID : GRID, "h-[30px] shrink-0")} style={{ marginRight: scrollbarWidth }}>
        {COLUMNS.map(({ key, label }) => (
          <button
            key={key}
            type="button"
            onClick={() => onSort(key)}
            className={cn(
              "flex items-center text-xs font-semibold whitespace-nowrap text-subtle-foreground hover:text-foreground",
              key !== "name" && "justify-end",
              key === sortKey && "text-foreground",
            )}
          >
            <span className="relative">
              {label}
              {/* 화살표는 글자 밖에 띄워 제목과 아래 숫자의 끝을 맞춘다 */}
              {key === sortKey && (
                <span className="absolute top-1/2 left-full -translate-y-1/2 [&>svg]:size-2.5">
                  <SortIcon column={key} activeColumn={sortKey} direction={sortDir} />
                </span>
              )}
            </span>
          </button>
        ))}
      </div>

      {/* 페이지가 아니라 이 상자 안에서 스크롤한다. */}
      <div
        ref={scrollRef}
        onScroll={(event) => {
          scrollOffsetRef.current = event.currentTarget.scrollTop;
        }}
        className="min-h-0 flex-1 overflow-x-hidden overflow-y-auto overscroll-contain"
      >
        <div className="relative w-full" style={{ height: virtualizer.getTotalSize() }}>
          {virtualizer.getVirtualItems().map((item) => {
            const coin = coins[item.index];
            return (
              <CoinRow
                key={coin.symbol}
                coin={coin}
                baseCurrency={baseCurrency}
                isSelected={selectedSymbol === coin.symbol}
                compact={compact}
                style={virtualRowStyle(item, rowHeight)}
                onSelect={onSelect}
              />
            );
          })}
        </div>
      </div>
    </>
  );
}
