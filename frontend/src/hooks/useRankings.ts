import { useCallback, useEffect, useRef, useState } from "react";
import {
  getMyRanking,
  getRankings,
  getRankingStats,
  type MyRanking,
  type RankingItem,
  type RankingStats,
} from "@/lib/api/ranking-api";
import type { RankingPeriod } from "@/lib/types/ranking";

const PAGE_SIZE = 20;

export interface RankingBoard {
  entries: RankingItem[];
  /** 더 볼 순위가 없으면 null */
  nextCursor: number | null;
  /** 못 받아왔으면 null */
  stats: RankingStats | null;
  /** 아직 순위가 없으면 null, 못 받아왔으면 undefined */
  myRanking: MyRanking | null | undefined;
  more: "idle" | "loading" | "failed";
}

interface LoadedBoard {
  key: string;
  /** 못 받아왔으면 null */
  board: RankingBoard | null;
}

const settled = <T,>(result: PromiseSettledResult<T>) => (result.status === "fulfilled" ? result.value : undefined);

/** 한 기간의 순위표와 통계, 내 순위. 통계나 내 순위만 못 받아오면 순위표는 그대로 보여 준다. */
export function useRankings(period: RankingPeriod, userId: number | null) {
  const [loaded, setLoaded] = useState<LoadedBoard | null>(null);
  // 기간을 빠르게 옮기면 먼저 보낸 요청이 늦게 돌아올 수 있다. 마지막으로 보낸 요청의 답만 쓴다.
  const requestRef = useRef(0);
  const key = `${period}:${userId}`;

  const reload = useCallback(() => {
    const request = ++requestRef.current;

    Promise.allSettled([
      getRankings({ period, size: PAGE_SIZE }),
      getRankingStats(period),
      userId === null ? null : getMyRanking(userId, period),
    ]).then(([page, stats, myRanking]) => {
      if (request !== requestRef.current) return;

      const first = settled(page);
      setLoaded({
        key,
        board: first
          ? {
              entries: first.content,
              nextCursor: first.hasNext ? first.nextCursor : null,
              stats: settled(stats) ?? null,
              myRanking: settled(myRanking),
              more: "idle",
            }
          : null,
      });
    });
  }, [period, userId, key]);

  useEffect(() => {
    reload();
  }, [reload]);

  const current = loaded?.key === key ? loaded : null;
  const board = current?.board ?? null;

  const update = (patch: (board: RankingBoard) => Partial<RankingBoard>) =>
    setLoaded((prev) => (prev?.board ? { ...prev, board: { ...prev.board, ...patch(prev.board) } } : prev));

  const loadMore = async () => {
    if (!board || board.nextCursor === null || board.more === "loading") return;
    const request = requestRef.current;
    update(() => ({ more: "loading" }));
    try {
      const page = await getRankings({ period, cursorRank: board.nextCursor, size: PAGE_SIZE });
      if (request !== requestRef.current) return;
      update((prev) => ({
        entries: [...prev.entries, ...page.content],
        nextCursor: page.hasNext ? page.nextCursor : null,
        more: "idle",
      }));
    } catch {
      if (request === requestRef.current) update(() => ({ more: "failed" }));
    }
  };

  const retry = () => {
    setLoaded(null);
    reload();
  };

  return { board, isLoading: current === null, loadMore, retry };
}
