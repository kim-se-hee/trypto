import { useMemo, useState } from "react";
import { useNavigate } from "react-router-dom";
import { AppShell } from "@/components/layout/AppShell";
import { MeVsMe } from "@/components/regret/MeVsMe";
import { RegretChart } from "@/components/regret/RegretChart";
import { RegretHero } from "@/components/regret/RegretHero";
import { ViolationTradeList } from "@/components/regret/ViolationTradeList";
import { NoticePanel } from "@/components/ui/notice-panel";
import { useAuth } from "@/contexts/AuthContext";
import { useRound } from "@/contexts/RoundContext";
import { useIsNarrow } from "@/hooks/useMediaQuery";
import { useRegret, type Regret } from "@/hooks/useRegret";
import { btcHoldProfitRate, computeSimulationLine } from "@/lib/types/regret";
import type { RuleType } from "@/lib/types/round";

const NOTICE_CLASS = "md:pt-[76px] md:pb-[84px]";

export function RegretPage() {
  const navigate = useNavigate();
  const { user } = useAuth();
  const { activeRound } = useRound();
  const { regret, isLoading, retry } = useRegret(activeRound?.roundId ?? null, user?.userId ?? null);

  const renderContent = () => {
    if (!activeRound) {
      return (
        <NoticePanel
          title="진행 중인 라운드가 없습니다"
          description="라운드를 시작하면 여기에서 복기할 수 있습니다."
          actionLabel="새 라운드 시작"
          onAction={() => navigate("/round/new")}
          className={NOTICE_CLASS}
        />
      );
    }
    if (isLoading) {
      return (
        <p className="py-20 text-center text-sm font-medium text-muted-foreground">투자 복기를 불러오는 중입니다.</p>
      );
    }
    if (!regret) {
      return (
        <NoticePanel
          title="투자 복기를 불러오지 못했습니다"
          description="잠시 후 다시 시도해 주세요."
          actionLabel="다시 시도"
          onAction={retry}
          className={NOTICE_CLASS}
        />
      );
    }
    if (!regret.report.isAggregated) {
      return (
        <NoticePanel
          title="아직 복기할 기록이 없습니다"
          description="투자 복기는 매일 밤 자정에 집계됩니다."
          actionLabel="거래하러 가기"
          onAction={() => navigate("/market")}
          className={NOTICE_CLASS}
        />
      );
    }
    return <RegretContent key={activeRound.roundId} regret={regret} />;
  };

  return (
    <AppShell>
      <main className="mx-auto flex max-w-[1320px] flex-col gap-3 px-3.5 pt-1 pb-4 md:gap-[18px] md:px-6 md:pt-[22px] md:pb-[30px]">
        <h1 className="sr-only">투자 복기</h1>
        {renderContent()}
      </main>
    </AppShell>
  );
}

function RegretContent({ regret: { report, chart } }: { regret: Regret }) {
  const isNarrow = useIsNarrow();
  const [disabledRules, setDisabledRules] = useState<ReadonlySet<RuleType>>(new Set());
  const [btcHoldEnabled, setBtcHoldEnabled] = useState(true);

  const enabledRules = useMemo(
    () => new Set(report.rules.map(({ ruleType }) => ruleType).filter((ruleType) => !disabledRules.has(ruleType))),
    [report.rules, disabledRules],
  );
  const ruleFollowed = useMemo(
    () => computeSimulationLine(chart.snapshots, enabledRules, report.violationTrades, chart.emergencyCharges),
    [chart.snapshots, chart.emergencyCharges, enabledRules, report.violationTrades],
  );

  const toggleRule = (ruleType: RuleType) => {
    setDisabledRules((prev) => {
      const next = new Set(prev);
      if (!next.delete(ruleType)) next.add(ruleType);
      return next;
    });
  };

  return (
    <>
      <RegretHero summary={report.summary} compact={isNarrow} />
      <RegretChart
        snapshots={chart.snapshots}
        ruleFollowed={enabledRules.size > 0 ? ruleFollowed : null}
        // 비트코인 시세를 몰라 모두 0원이면 그리지 않는다.
        btcHold={btcHoldEnabled && chart.btcHoldValues.some((value) => value > 0) ? chart.btcHoldValues : null}
        violationDates={chart.violationDates}
        compact={isNarrow}
      />
      <div className="grid gap-3 md:gap-[18px] min-[1241px]:grid-cols-[minmax(0,1fr)_minmax(0,1.3fr)]">
        <MeVsMe
          rules={report.rules}
          enabledRules={enabledRules}
          onToggleRule={toggleRule}
          btcHoldRate={btcHoldProfitRate(chart.btcHoldValues)}
          btcHoldEnabled={btcHoldEnabled}
          onToggleBtcHold={() => setBtcHoldEnabled((prev) => !prev)}
        />
        <ViolationTradeList trades={report.violationTrades} compact={isNarrow} />
      </div>
      <p className="mx-1.5 text-xs leading-relaxed font-medium text-subtle-foreground md:text-[12.5px]">
        모의투자 데이터입니다. 규칙 준수 시 자산은 시뮬레이션 결과입니다.{" "}
        <span className="inline-block">바이낸스의 금액은 1달러를 1,400원으로 계산합니다.</span>
      </p>
    </>
  );
}
