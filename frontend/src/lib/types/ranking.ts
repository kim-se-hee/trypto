export type RankingPeriod = "daily" | "weekly" | "monthly";

interface RankingPeriodInfo {
  label: string;
  /** 순위에 오르려면 라운드를 시작한 지 얼마나 지나야 하는지. 그만큼 전의 자산과 비교해 순위를 매긴다. */
  requiredAge: string;
}

export const RANKING_PERIODS: Record<RankingPeriod, RankingPeriodInfo> = {
  daily: { label: "일간", requiredAge: "하루가" },
  weekly: { label: "주간", requiredAge: "7일이" },
  monthly: { label: "월간", requiredAge: "30일이" },
};

/** 보유 코인을 볼 수 있는 마지막 순위 */
export const MAX_VIEWABLE_RANK = 100;

export interface Ranker {
  userId: number;
  nickname: string;
  rank: number;
}
