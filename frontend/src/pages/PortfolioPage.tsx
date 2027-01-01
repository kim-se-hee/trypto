import { useNavigate, useSearchParams } from "react-router-dom";
import { AppShell } from "@/components/layout/AppShell";
import { AssetSummaryCard } from "@/components/portfolio/AssetSummaryCard";
import { DonutChart } from "@/components/portfolio/DonutChart";
import { HoldingsTable } from "@/components/portfolio/HoldingsTable";
import { NoticePanel } from "@/components/ui/notice-panel";
import { SegmentedControl } from "@/components/ui/segmented-control";
import { useAuth } from "@/contexts/AuthContext";
import { useRound } from "@/contexts/RoundContext";
import { useIsNarrow } from "@/hooks/useMediaQuery";
import { usePortfolio } from "@/hooks/usePortfolio";
import { buildSlices, tonesOf } from "@/lib/donut";
import { EXCHANGES } from "@/lib/types/coins";
import { cn } from "@/lib/utils";

export function PortfolioPage() {
  const navigate = useNavigate();
  const [searchParams, setSearchParams] = useSearchParams();
  const isNarrow = useIsNarrow();
  const { user } = useAuth();
  const { activeRound } = useRound();

  const wallets = activeRound?.wallets ?? [];
  const exchanges = EXCHANGES.filter((e) => wallets.some((w) => w.exchangeId === e.id));
  const exchange = exchanges.find((e) => e.key === searchParams.get("exchange")) ?? exchanges[0] ?? null;
  const wallet = wallets.find((w) => w.exchangeId === exchange?.id) ?? null;

  const { portfolio, isLoading, retry } = usePortfolio(wallet, user?.userId ?? null);

  const renderContent = () => {
    if (!exchange) {
      return (
        <NoticePanel
          title="진행 중인 라운드가 없습니다"
          description="라운드를 시작하면 산 코인이 여기에 나옵니다."
          actionLabel="새 라운드 시작"
          onAction={() => navigate("/round/new")}
          className="md:pt-[76px] md:pb-[84px]"
        />
      );
    }
    if (isLoading) {
      return (
        <p className="py-20 text-center text-sm font-medium text-muted-foreground">포트폴리오를 불러오는 중입니다.</p>
      );
    }
    if (!portfolio) {
      return (
        <NoticePanel
          title="포트폴리오를 불러오지 못했습니다"
          description="잠시 후 다시 시도해 주세요."
          actionLabel="다시 시도"
          onAction={retry}
          className="md:pt-[76px] md:pb-[84px]"
        />
      );
    }

    const slices = buildSlices(portfolio);
    // 가진 것이 하나도 없으면 나눌 조각이 없어 도넛 차트를 그리지 않는다.
    const hasAsset = slices.length > 0;

    return (
      <>
        <AssetSummaryCard portfolio={portfolio} compact={isNarrow} />
        <div
          className={cn(
            "grid gap-3 md:gap-[18px]",
            hasAsset && "min-[1240px]:grid-cols-[minmax(0,1fr)_320px]",
          )}
        >
          {portfolio.holdings.length > 0 ? (
            <HoldingsTable
              key={exchange.key}
              holdings={portfolio.holdings}
              baseCurrency={portfolio.baseCurrency}
              exchangeKey={exchange.key}
              tones={tonesOf(slices)}
              compact={isNarrow}
            />
          ) : (
            <NoticePanel
              title="아직 산 코인이 없습니다"
              description="마켓에서 산 코인이 여기에 나옵니다."
              actionLabel="마켓으로 가기"
              onAction={() => navigate(`/market?exchange=${exchange.key}`)}
            />
          )}
          {hasAsset && <DonutChart key={exchange.key} slices={slices} baseCurrency={portfolio.baseCurrency} />}
        </div>
        <p className="mx-1.5 text-[12.5px] font-medium text-subtle-foreground max-md:hidden">모의투자 데이터입니다.</p>
      </>
    );
  };

  return (
    <AppShell>
      <main className="mx-auto flex max-w-[1320px] flex-col gap-3 px-3.5 pt-1 pb-4 md:gap-[18px] md:px-6 md:pt-[22px] md:pb-[30px]">
        <h1 className="sr-only">포트폴리오</h1>
        {exchange && (
          <SegmentedControl
            label="거래소"
            tone="brand"
            fullWidth
            size={isNarrow ? "lg" : "default"}
            className={cn("shrink-0 bg-card", !isNarrow && "w-full max-w-[380px] rounded-[20px]")}
            itemClassName={isNarrow ? "px-0" : "h-10 rounded-[15px] px-0 text-[15px] tracking-[-0.02em]"}
            items={exchanges.map(({ key, name }) => ({ value: key, label: name }))}
            value={exchange.key}
            onChange={(key) => setSearchParams({ exchange: key })}
          />
        )}
        {renderContent()}
      </main>
    </AppShell>
  );
}
