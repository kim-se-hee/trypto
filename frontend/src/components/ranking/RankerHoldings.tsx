import type { ElementType, ReactNode } from "react";
import { UserAvatar } from "@/components/layout/UserAvatar";
import { ProfitRateText } from "@/components/ranking/ProfitRateText";
import { Button } from "@/components/ui/button";
import { CoinIcon } from "@/components/ui/CoinIcon";
import { useAuth } from "@/contexts/AuthContext";
import { useLoginPrompt } from "@/contexts/LoginPromptContext";
import { useRankerHoldings } from "@/hooks/useRankerHoldings";
import { EXCHANGES } from "@/lib/types/coins";
import { MAX_VIEWABLE_RANK, type Ranker, type RankingPeriod } from "@/lib/types/ranking";

interface RankerHoldingsProps {
  ranker: Ranker;
  period: RankingPeriod;
  /** 닉네임을 적는 제목. 창 안에서는 창 제목을 준다. */
  heading?: ElementType;
}

/** 랭커가 가진 코인과 그 비율. 수량과 금액은 공개하지 않는다. */
export function RankerHoldings({ ranker, period, heading: Heading = "h2" }: RankerHoldingsProps) {
  const { user, isAuthenticated } = useAuth();
  const { promptLogin } = useLoginPrompt();
  const canView = isAuthenticated && ranker.rank <= MAX_VIEWABLE_RANK;
  const { holdings, errorCode, isLoading, retry } = useRankerHoldings(canView ? ranker.userId : null, period);

  const renderBody = () => {
    if (!isAuthenticated) {
      return (
        <Notice action={<Button onClick={promptLogin}>로그인</Button>}>로그인하면 보유 코인을 볼 수 있습니다.</Notice>
      );
    }
    if (!canView) return <Notice>보유 코인은 {MAX_VIEWABLE_RANK}위까지 공개됩니다.</Notice>;
    if (isLoading) return <Notice>보유 코인을 불러오는 중입니다.</Notice>;
    if (errorCode === "ROUND_NOT_ACTIVE") return <Notice>진행 중인 라운드가 없습니다.</Notice>;
    if (!holdings) {
      return (
        <Notice
          action={
            <Button variant="outline" onClick={retry}>
              다시 시도
            </Button>
          }
        >
          보유 코인을 불러오지 못했습니다.
        </Notice>
      );
    }
    if (holdings.length === 0) return <Notice>보유한 코인이 없습니다.</Notice>;

    const largest = holdings[0].assetRatio;
    return (
      // 넓은 화면에서는 판이 따라다니므로 코인이 많아도 화면보다 길어지지 않게 목록만 굴린다.
      <ul className="-mr-3 grid grid-cols-[30px_minmax(0,1fr)_minmax(59px,auto)] gap-x-[11px] pr-3 text-[13.5px] font-bold min-[981px]:max-h-[max(240px,calc(100dvh-430px))] min-[981px]:overflow-y-auto">
        <li
          aria-hidden="true"
          className="col-span-3 grid grid-cols-subgrid pb-[5px] text-right text-xs font-semibold text-muted-foreground"
        >
          <span className="col-start-2">비율</span>
          <span>수익률</span>
        </li>
        {holdings.map((holding) => (
          <li
            key={`${holding.exchangeName}-${holding.coinSymbol}`}
            className="col-span-3 grid grid-cols-subgrid items-center pb-3.5 last:pb-0"
          >
            <CoinIcon symbol={holding.coinSymbol} />
            <div className="min-w-0">
              <p className="mb-1 flex items-baseline gap-1.5">
                <span className="truncate">{holding.coinSymbol}</span>
                <span className="shrink-0 text-[12.5px] font-medium text-muted-foreground">
                  {exchangeLabel(holding.exchangeName)}
                </span>
                <span className="ml-auto shrink-0">
                  <span className="sr-only">비율 </span>
                  {holding.assetRatio.toFixed(1)}%
                </span>
              </p>
              <div className="h-2.5 overflow-hidden rounded-full bg-muted">
                <div
                  className="h-full rounded-full bg-primary"
                  style={{ width: `${largest > 0 ? (holding.assetRatio / largest) * 100 : 0}%` }}
                />
              </div>
            </div>
            <span className="text-right whitespace-nowrap">
              <span className="sr-only">수익률 </span>
              <ProfitRateText percent={holding.profitRate} />
            </span>
          </li>
        ))}
      </ul>
    );
  };

  return (
    <>
      <div className="mb-4 flex items-center gap-[11px]">
        <UserAvatar userId={ranker.userId === user?.userId ? undefined : ranker.userId} className="size-[46px]" />
        <div className="min-w-0">
          <Heading className="truncate font-display text-base leading-[1.3] tracking-normal">
            {ranker.nickname}
          </Heading>
          <p className="text-[13px] font-medium text-muted-foreground">{ranker.rank}위가 가진 코인</p>
        </div>
      </div>
      {renderBody()}
    </>
  );
}

function Notice({ children, action }: { children: ReactNode; action?: ReactNode }) {
  return (
    <div className="flex flex-col items-center gap-3.5 py-6 text-center text-sm font-medium text-muted-foreground">
      <p>{children}</p>
      {action}
    </div>
  );
}

/** 서버는 거래소를 UPBIT 처럼 영문으로 준다. */
function exchangeLabel(name: string): string {
  return EXCHANGES.find((exchange) => exchange.key === name.toLowerCase())?.name ?? name;
}
