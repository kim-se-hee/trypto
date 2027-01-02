import { useCallback, useEffect, useRef, useState } from "react";
import {
  getRegretChart,
  getRegretReport,
  type RegretChartData,
  type RegretReportData,
} from "@/lib/api/regret-api";

export interface Regret {
  report: RegretReportData;
  chart: RegretChartData;
}

interface LoadedRegret {
  roundId: number;
  /** 못 받아왔으면 null */
  regret: Regret | null;
}

/** 한 라운드의 복기 리포트와 자산 그래프. */
export function useRegret(roundId: number | null, userId: number | null) {
  const [loaded, setLoaded] = useState<LoadedRegret | null>(null);
  const requestRef = useRef(0);

  const reload = useCallback(() => {
    const request = ++requestRef.current;
    if (roundId === null || userId === null) return;

    Promise.all([getRegretReport(roundId, userId), getRegretChart(roundId, userId)])
      .then(([report, chart]) => ({ report, chart }))
      .catch(() => null)
      .then((regret) => {
        if (request === requestRef.current) setLoaded({ roundId, regret });
      });
  }, [roundId, userId]);

  useEffect(() => {
    reload();
  }, [reload]);

  const current = loaded !== null && loaded.roundId === roundId ? loaded : null;

  const retry = () => {
    setLoaded(null);
    reload();
  };

  return { regret: current?.regret ?? null, isLoading: roundId !== null && current === null, retry };
}
