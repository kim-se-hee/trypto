import { useState } from "react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { AppShell } from "@/components/layout/AppShell";
import { Podium } from "@/components/ranking/Podium";
import { RankerHoldings } from "@/components/ranking/RankerHoldings";
import { RankingStatsCard } from "@/components/ranking/RankingStatsCard";
import { RankingTable } from "@/components/ranking/RankingTable";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { NoticePanel } from "@/components/ui/notice-panel";
import { SegmentedControl } from "@/components/ui/segmented-control";
import { useAuth } from "@/contexts/AuthContext";
import { useLoginPrompt } from "@/contexts/LoginPromptContext";
import { useMediaQuery } from "@/hooks/useMediaQuery";
import { useRankings, type RankingBoard } from "@/hooks/useRankings";
import { RANKING_PERIODS, type Ranker, type RankingPeriod } from "@/lib/types/ranking";

const PERIODS = Object.keys(RANKING_PERIODS) as RankingPeriod[];

export function RankingPage() {
  const navigate = useNavigate();
  const [searchParams, setSearchParams] = useSearchParams();
  const { user, isAuthLoading } = useAuth();

  const period = PERIODS.find((key) => key === searchParams.get("period")) ?? "daily";
  const { board, isLoading, loadMore, retry } = useRankings(period, user?.userId ?? null);

  const renderContent = () => {
    // 로그인했는지 알기 전에 그리면 로그인하라는 말이 잠깐 비친다.
    if (isLoading || isAuthLoading) {
      return <p className="py-20 text-center text-sm font-medium text-muted-foreground">랭킹을 불러오는 중입니다.</p>;
    }
    if (!board) {
      return (
        <NoticePanel
          title="랭킹을 불러오지 못했습니다"
          description="잠시 후 다시 시도해 주세요."
          actionLabel="다시 시도"
          onAction={retry}
        />
      );
    }
    if (board.entries.length === 0) {
      return (
        <NoticePanel
          title="아직 집계된 랭킹이 없습니다"
          description="랭킹은 매일 밤 자정에 집계됩니다."
          actionLabel="거래하러 가기"
          onAction={() => navigate("/market")}
        />
      );
    }
    return <Board key={period} board={board} period={period} onLoadMore={() => void loadMore()} />;
  };

  return (
    <AppShell>
      <main className="mx-auto flex max-w-[1180px] flex-col gap-3.5 px-3.5 pt-1 pb-[22px] md:gap-[18px] md:px-6 md:pt-6 md:pb-[34px]">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h1 className="font-display text-4xl leading-tight tracking-[-0.02em] max-md:sr-only">랭킹</h1>
            <p className="text-[14.5px] font-medium text-muted-foreground">
              {RANKING_PERIODS[period].label} 수익률 기준 순위
            </p>
          </div>
          <SegmentedControl
            label="기간"
            tone="brand"
            className="rounded-[20px] bg-card"
            itemClassName="h-[38px] rounded-[15px] px-[13px] text-[15px]"
            items={PERIODS.map((value) => ({ value, label: RANKING_PERIODS[value].label }))}
            value={period}
            onChange={(next) => setSearchParams({ period: next })}
          />
        </div>
        {renderContent()}
      </main>
    </AppShell>
  );
}

interface BoardProps {
  board: RankingBoard;
  period: RankingPeriod;
  onLoadMore: () => void;
}

function Board({ board, period, onLoadMore }: BoardProps) {
  const { user } = useAuth();
  const { promptLogin } = useLoginPrompt();
  // 한 단으로 쓰는 폭에서는 코인 판이 순위표 아래로 내려가 눌러도 안 보인다. 그때는 창으로 띄운다.
  const isSingleColumn = useMediaQuery("(max-width: 980px)");
  const [selected, setSelected] = useState<Ranker>(board.entries[0]);
  const [isDialogOpen, setIsDialogOpen] = useState(false);

  const { entries, myRanking } = board;
  const shown = isSingleColumn ? entries[0] : selected;
  const selectedUserId = isSingleColumn ? undefined : selected.userId;

  const select = (ranker: Ranker) => {
    // 순위는 누구나 보지만 남이 가진 코인은 로그인해야 볼 수 있다.
    if (!user) {
      promptLogin();
      return;
    }
    setSelected(ranker);
    if (isSingleColumn) setIsDialogOpen(true);
  };

  const renderMyNotice = () => {
    if (!user) {
      return (
        <>
          로그인하면 내 순위를 볼 수 있습니다.
          <Button size="sm" onClick={promptLogin}>
            로그인
          </Button>
        </>
      );
    }
    if (myRanking === undefined) return "내 순위를 불러오지 못했습니다.";
    if (myRanking === null) {
      return `아직 순위가 없습니다. 라운드를 시작한 지 ${RANKING_PERIODS[period].requiredAge} 지나고 거래 기록이 있으면 순위에 오릅니다.`;
    }
    return null;
  };

  return (
    <div className="grid items-start gap-[18px] min-[981px]:grid-cols-[minmax(0,1fr)_316px]">
      <div className="flex min-w-0 flex-col gap-[18px]">
        <Podium entries={entries.slice(0, 3)} selectedUserId={selectedUserId} onSelect={select} />
        <RankingTable
          entries={entries.slice(3)}
          myEntry={user && myRanking ? { ...myRanking, userId: user.userId } : null}
          myNotice={renderMyNotice()}
          myUserId={user?.userId ?? null}
          selectedUserId={selectedUserId}
          onSelect={select}
          hasNext={board.nextCursor !== null}
          more={board.more}
          onLoadMore={onLoadMore}
        />
      </div>

      <aside className="flex min-w-0 flex-col gap-[18px] min-[981px]:sticky min-[981px]:top-[82px]">
        <section aria-label="선택한 사람이 가진 코인" className="panel px-[22px] pt-5 pb-6">
          <RankerHoldings ranker={shown} period={period} />
        </section>
        <RankingStatsCard period={period} stats={board.stats} />
      </aside>

      <Dialog open={isDialogOpen} onOpenChange={setIsDialogOpen}>
        <DialogContent
          aria-describedby={undefined}
          onOpenAutoFocus={(event) => {
            // 닫기 버튼에 테두리가 생기지 않게 창 자체에 초점을 둔다.
            event.preventDefault();
            (event.currentTarget as HTMLElement).focus();
          }}
        >
          <div>
            <RankerHoldings ranker={selected} period={period} heading={DialogTitle} />
          </div>
        </DialogContent>
      </Dialog>
    </div>
  );
}
