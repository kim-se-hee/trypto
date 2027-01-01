import { useEffect, useState } from "react";
import { getRankerPortfolio, type RankerHolding } from "@/lib/api/ranking-api";
import { isApiClientError } from "@/lib/api/types";
import type { RankingPeriod } from "@/lib/types/ranking";

interface LoadedHoldings {
  key: string;
  /** 못 받아왔으면 null */
  holdings: RankerHolding[] | null;
  errorCode: string | null;
}

/** 랭커가 가진 코인. 비율이 큰 것부터 늘어놓는다. userId 가 null 이면 받아오지 않는다. */
export function useRankerHoldings(userId: number | null, period: RankingPeriod) {
  const [loaded, setLoaded] = useState<LoadedHoldings | null>(null);
  const [attempt, setAttempt] = useState(0);
  const key = `${period}:${userId}:${attempt}`;

  useEffect(() => {
    if (userId === null) return;
    let canceled = false;

    getRankerPortfolio(userId, period)
      .then(({ holdings }) => {
        if (canceled) return;
        setLoaded({ key, holdings: [...holdings].sort((a, b) => b.assetRatio - a.assetRatio), errorCode: null });
      })
      .catch((error: unknown) => {
        if (canceled) return;
        setLoaded({ key, holdings: null, errorCode: isApiClientError(error) ? error.code : null });
      });

    return () => {
      canceled = true;
    };
  }, [userId, period, key]);

  const current = loaded?.key === key ? loaded : null;

  return {
    holdings: current?.holdings ?? null,
    errorCode: current?.errorCode ?? null,
    isLoading: userId !== null && current === null,
    retry: () => setAttempt((prev) => prev + 1),
  };
}
