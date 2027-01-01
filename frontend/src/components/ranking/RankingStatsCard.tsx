import { ProfitRateText } from "@/components/ranking/ProfitRateText";
import type { RankingStats } from "@/lib/api/ranking-api";
import { RANKING_PERIODS, type RankingPeriod } from "@/lib/types/ranking";

interface RankingStatsCardProps {
  period: RankingPeriod;
  /** 못 받아왔으면 null */
  stats: RankingStats | null;
}

export function RankingStatsCard({ period, stats }: RankingStatsCardProps) {
  const title = `${RANKING_PERIODS[period].label} 통계`;

  return (
    <section
      aria-label={title}
      className="rounded-3xl border border-b-4 border-highlight-border bg-highlight-soft px-[22px] pt-5 pb-[22px]"
    >
      <h2 className="mb-3 font-display text-lg leading-[1.3]">{title}</h2>
      {stats ? (
        <dl className="flex flex-col gap-2.5 text-[14.5px] *:flex *:justify-between [&_dd]:font-bold [&_dt]:font-medium [&_dt]:text-muted-foreground">
          <div>
            <dt>참여자</dt>
            <dd>{stats.totalParticipants.toLocaleString("ko-KR")}명</dd>
          </div>
          <div>
            <dt>최고 수익률</dt>
            <dd>
              <ProfitRateText percent={stats.maxProfitRate} />
            </dd>
          </div>
          <div>
            <dt>평균 수익률</dt>
            <dd>
              <ProfitRateText percent={stats.avgProfitRate} />
            </dd>
          </div>
        </dl>
      ) : (
        <p className="text-sm font-medium text-muted-foreground">통계를 불러오지 못했습니다.</p>
      )}
    </section>
  );
}
