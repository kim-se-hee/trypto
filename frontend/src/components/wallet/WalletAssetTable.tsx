import { useMemo, useState, type CSSProperties } from "react";
import { Check, Lock } from "lucide-react";
import { CoinSearchInput } from "@/components/market/CoinSearchInput";
import { CoinIcon } from "@/components/ui/CoinIcon";
import { useVirtualList, virtualRowStyle } from "@/hooks/useVirtualList";
import { buildCoinSearchIndex, createCoinMatcher } from "@/lib/coin-search";
import { formatFiatEstimate } from "@/lib/formatters";
import { formatQuantityShort } from "@/lib/order-format";
import { isSmallAsset, type ValuedAsset } from "@/lib/wallet";
import { cn } from "@/lib/utils";

interface WalletAssetTableProps {
  /** 평가금액이 큰 것부터 늘어놓은 목록 */
  assets: ValuedAsset[];
  baseCurrency: string;
  selectedCoinId: number | null;
  onSelect: (coinId: number) => void;
  /** 좁은 화면. 네 칸이 들어가지 않아 사용 가능과 잠금은 묶인 수량이 있을 때만 보유수량 아래에 적는다. */
  compact?: boolean;
}

// 가상화는 행 높이를 미리 알아야 스크롤 높이를 계산할 수 있다. 행은 높이를 고정한다.
const ROW_HEIGHT = 66;

const GRID = "grid grid-cols-[38fr_24fr_19fr_19fr] items-center gap-x-2 px-3.5";
const COMPACT_GRID = "grid grid-cols-[minmax(0,1fr)_auto] items-center gap-2 px-2.5";

const LockedQuantity = ({ value }: { value: number }) => (
  <span className="inline-flex items-center gap-1">
    <Lock className="size-[13px]" strokeWidth={2.6} aria-hidden />
    {formatQuantityShort(value)}
  </span>
);

interface AssetRowProps {
  asset: ValuedAsset;
  baseCurrency: string;
  isSelected: boolean;
  compact: boolean;
  style: CSSProperties;
  onSelect: (coinId: number) => void;
}

function AssetRow({ asset, baseCurrency, isSelected, compact, style, onSelect }: AssetRowProps) {
  const isHeld = asset.quantity > 0;

  return (
    <button
      type="button"
      aria-current={isSelected || undefined}
      onClick={() => onSelect(asset.coinId)}
      style={style}
      className={cn(
        compact ? COMPACT_GRID : GRID,
        "rounded-2xl text-right outline-none focus-visible:ring-[3px] focus-visible:ring-ring focus-visible:ring-inset",
        isSelected ? "bg-accent" : "hover:bg-accent/50",
      )}
    >
      <span className="flex min-w-0 items-center gap-[11px] text-left">
        {/* 아주 좁은 폰에서는 아이콘보다 이름이 보이는 게 낫다 */}
        <CoinIcon symbol={asset.coinSymbol} size={36} className="max-[339px]:hidden" />
        <span className="min-w-0 leading-[1.3]">
          <span className="block truncate text-[15px] font-bold">{asset.coinName}</span>
          <span className="block truncate text-[12.5px] font-medium text-subtle-foreground">{asset.coinSymbol}</span>
        </span>
      </span>

      <span className="text-[15px] leading-[1.3] font-semibold whitespace-nowrap">
        {isHeld ? formatQuantityShort(asset.quantity) : "—"}
        {isHeld && (
          <span className="block text-[12.5px] font-medium text-subtle-foreground">
            {formatFiatEstimate(asset.value, baseCurrency)}
          </span>
        )}
        {compact && asset.locked > 0 && (
          <span className="flex justify-end gap-[9px] text-[12.5px] font-medium text-subtle-foreground">
            <span>사용 가능 {formatQuantityShort(asset.available)}</span>
            <LockedQuantity value={asset.locked} />
          </span>
        )}
      </span>

      {!compact && (
        <>
          <span className="text-[15px] font-medium whitespace-nowrap text-muted-foreground">
            {isHeld ? formatQuantityShort(asset.available) : "—"}
          </span>
          <span className="text-[15px] font-semibold whitespace-nowrap">
            {asset.locked > 0 ? <LockedQuantity value={asset.locked} /> : "—"}
          </span>
        </>
      )}
    </button>
  );
}

export function WalletAssetTable({
  assets,
  baseCurrency,
  selectedCoinId,
  onSelect,
  compact = false,
}: WalletAssetTableProps) {
  const [searchQuery, setSearchQuery] = useState("");
  const [excludesSmall, setExcludesSmall] = useState(false);

  // 목록은 시세가 바뀔 때마다 새로 만들어진다. 이름은 검색하는 동안에만 푼다.
  const isSearching = searchQuery.trim() !== "";
  const searchIndex = useMemo(
    () =>
      buildCoinSearchIndex(
        isSearching ? assets.map(({ coinSymbol, coinName }) => ({ symbol: coinSymbol, name: coinName })) : [],
      ),
    [assets, isSearching],
  );

  const matches = createCoinMatcher(searchQuery, searchIndex);
  const shown = assets.filter(
    (asset) => (!matches || matches(asset.coinSymbol)) && !(excludesSmall && isSmallAsset(asset, baseCurrency)),
  );

  const { scrollRef, virtualizer, scrollbarWidth } = useVirtualList({ count: shown.length, rowHeight: ROW_HEIGHT });

  const searchInput = (
    <CoinSearchInput
      value={searchQuery}
      onChange={setSearchQuery}
      placeholder="코인 검색"
      className={compact ? undefined : "w-[210px] flex-none"}
    />
  );

  return (
    <section
      aria-label="자산 목록"
      className={cn(
        "panel flex min-h-0 flex-col",
        compact ? "px-1.5 pt-3 pb-2" : "px-3.5 pt-[18px] pb-3.5 min-[981px]:max-h-full min-[981px]:self-start",
      )}
    >
      <div className={cn("flex shrink-0 items-center gap-4", compact ? "pr-3 pl-3" : "px-3.5 pb-3")}>
        <h2 className="mr-auto text-[17px] leading-[1.2] font-extrabold">자산 목록</h2>
        <button
          type="button"
          aria-pressed={excludesSmall}
          onClick={() => setExcludesSmall((excludes) => !excludes)}
          className={cn(
            "pressable flex h-11 items-center gap-2 text-[13.5px] font-semibold",
            excludesSmall ? "text-foreground" : "text-muted-foreground",
          )}
        >
          <span
            className={cn(
              "flex size-5 items-center justify-center rounded-[7px] border-2",
              excludesSmall ? "border-brand bg-brand text-brand-foreground" : "border-subtle-foreground",
            )}
          >
            {excludesSmall && <Check className="size-3.5" strokeWidth={3.5} aria-hidden />}
          </span>
          소액 제외
        </button>
        {!compact && searchInput}
      </div>
      {compact && <div className="flex px-2 pb-2.5">{searchInput}</div>}

      {shown.length === 0 ? (
        <p className="py-16 text-center text-sm font-medium text-muted-foreground">
          {matches ? "검색 결과가 없습니다." : "보여 줄 코인이 없습니다."}
        </p>
      ) : (
        <>
          <div
            className={cn(
              compact ? COMPACT_GRID : GRID,
              "shrink-0 pb-2 text-right text-[12.5px] font-semibold text-subtle-foreground",
            )}
            style={{ marginRight: scrollbarWidth }}
          >
            <span className="text-left">코인</span>
            <span>보유수량</span>
            {!compact && (
              <>
                <span>사용 가능</span>
                <span>잠금</span>
              </>
            )}
          </div>

          {/* 페이지가 아니라 이 상자 안에서 스크롤한다. 끝의 반 줄은 아래에 더 있다는 표시다. */}
          <div
            ref={scrollRef}
            className={cn(
              "min-h-0 overflow-x-hidden overflow-y-auto",
              compact ? "max-h-[429px]" : "max-h-[561px] min-[981px]:max-h-none",
            )}
          >
            <div className="relative w-full" style={{ height: virtualizer.getTotalSize() }}>
              {virtualizer.getVirtualItems().map((item) => {
                const asset = shown[item.index];
                return (
                  <AssetRow
                    key={asset.coinId}
                    asset={asset}
                    baseCurrency={baseCurrency}
                    isSelected={asset.coinId === selectedCoinId}
                    compact={compact}
                    style={virtualRowStyle(item, ROW_HEIGHT - 2)}
                    onSelect={onSelect}
                  />
                );
              })}
            </div>
          </div>
        </>
      )}
    </section>
  );
}
