import type { ReactNode } from "react";
import { UserAvatar } from "@/components/layout/UserAvatar";
import { ProfitRateText } from "@/components/ranking/ProfitRateText";
import { Button } from "@/components/ui/button";
import type { RankingItem } from "@/lib/api/ranking-api";
import { cn } from "@/lib/utils";

interface RankingTableProps {
  /** 시상대에 오른 사람을 뺀 나머지 */
  entries: RankingItem[];
  /** 맨 위에 붙여 두는 내 순위 */
  myEntry: RankingItem | null;
  /** 내 순위를 보여 줄 수 없을 때 그 자리에 적는 말 */
  myNotice: ReactNode;
  myUserId: number | null;
  selectedUserId?: number;
  onSelect: (entry: RankingItem) => void;
  hasNext: boolean;
  more: "idle" | "loading" | "failed";
  onLoadMore: () => void;
}

// 너비가 360px 인 휴대폰에서도 열 글자쯤 되는 닉네임이 잘리지 않게 좁은 칸은 간격과 그림을 줄인다.
const rateCell = "pr-3 text-right min-[390px]:pr-[18px]";
const headCell = "pb-2 text-[12.5px] font-semibold whitespace-nowrap text-subtle-foreground";

export function RankingTable({
  entries,
  myEntry,
  myNotice,
  myUserId,
  selectedUserId,
  onSelect,
  hasNext,
  more,
  onLoadMore,
}: RankingTableProps) {
  // 내 순위가 바로 아래 첫 줄이면 같은 줄을 두 번 적지 않는다.
  const pinned = myEntry && myEntry.userId !== entries[0]?.userId ? myEntry : null;

  const row = (entry: RankingItem, isPinned = false) => {
    const isMe = entry.userId === myUserId;
    const cell = cn("h-[60px]", isMe ? "bg-accent first:rounded-l-[18px] last:rounded-r-[18px]" : "border-t border-divider");

    return (
      <tr
        key={isPinned ? "pinned" : entry.userId}
        className="cursor-pointer"
        onClick={() => onSelect(entry)}
      >
        <td className={cn(cell, "text-center")}>
          <span className={cn("font-display text-[17px]", !isMe && "text-muted-foreground")}>{entry.rank}</span>
        </td>
        <th scope="row" className={cn(cell, "pr-2 text-left")}>
          <button
            type="button"
            aria-pressed={selectedUserId === undefined ? undefined : selectedUserId === entry.userId}
            className="flex min-h-12 max-w-full items-center gap-2 rounded-lg text-[15px] font-bold outline-none focus-visible:ring-[3px] focus-visible:ring-ring min-[390px]:gap-[11px]"
          >
            <UserAvatar userId={isMe ? undefined : entry.userId} className="size-8 max-[339px]:hidden min-[390px]:size-[42px]" />
            <span className="truncate">{entry.nickname}</span>
            {isMe && (
              <span className="shrink-0 rounded-full bg-brand px-[9px] py-0.5 text-xs text-brand-foreground">나</span>
            )}
          </button>
        </th>
        <td className={cn(cell, "text-right text-sm font-medium whitespace-nowrap text-muted-foreground max-md:hidden")}>
          {entry.tradeCount.toLocaleString("ko-KR")}회 거래
        </td>
        <td className={cn(cell, rateCell, "text-base font-bold whitespace-nowrap")}>
          <ProfitRateText percent={entry.profitRate} />
        </td>
      </tr>
    );
  };

  return (
    <section aria-label="순위표" className="panel px-3.5 pt-[18px] pb-3.5">
      {myNotice && (
        <div className="mb-3 flex min-h-[60px] flex-wrap items-center justify-between gap-x-4 gap-y-2 rounded-[18px] bg-accent px-[18px] py-2.5 text-sm font-medium text-muted-foreground">
          {myNotice}
        </div>
      )}

      {(pinned || entries.length > 0) && (
        <table className="w-full table-fixed border-separate border-spacing-0">
          <thead>
            <tr>
              <th scope="col" className={cn(headCell, "w-11 text-center md:w-[84px]")}>
                순위
              </th>
              <th scope="col" className={cn(headCell, "text-left")}>
                닉네임
              </th>
              <th scope="col" className={cn(headCell, "w-[120px] text-right max-md:hidden")}>
                거래
              </th>
              <th scope="col" className={cn(headCell, rateCell, "w-[94px] min-[390px]:w-[108px] md:w-[150px]")}>
                수익률
              </th>
            </tr>
          </thead>
          <tbody>
            {pinned && row(pinned, true)}
            {entries.map((entry) => row(entry))}
          </tbody>
        </table>
      )}

      {hasNext && (
        <div className="px-1 pt-3">
          <Button
            variant="outline"
            className="h-[50px] w-full rounded-2xl"
            disabled={more === "loading"}
            onClick={onLoadMore}
          >
            {more === "loading" ? "불러오는 중" : "랭킹 더보기"}
          </Button>
          {more === "failed" && (
            <p role="alert" className="mt-2 text-center text-[13px] font-medium text-negative">
              순위를 더 불러오지 못했습니다.
            </p>
          )}
        </div>
      )}
    </section>
  );
}
