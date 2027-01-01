import { useCallback, useEffect, useRef, useState } from "react";
import { listOrderHistory, type OrderHistoryItem, type OrderStatus } from "@/lib/api/order-api";
import { toReadableError } from "@/lib/api/types";
import type { OrderTargetIds } from "@/lib/api/id-mapping";

const PAGE_SIZE = 20;

interface OrderPage {
  /** 어느 코인의 목록인지. 코인을 옮긴 직후 이전 코인의 주문이 비치지 않게 한다. */
  target: OrderTargetIds;
  items: OrderHistoryItem[];
  nextCursor: number | null;
  hasNext: boolean;
}

/** 한 코인의 주문 목록. target 이 없으면(로그인 전, 라운드 없음) 늘 비어 있다. */
export function useOrderList(target: OrderTargetIds | null, status: OrderStatus) {
  const [page, setPage] = useState<OrderPage | null>(null);
  const [error, setError] = useState("");
  const [isLoadingMore, setIsLoadingMore] = useState(false);
  // 코인을 빠르게 옮기면 먼저 보낸 요청이 늦게 돌아올 수 있다. 마지막으로 보낸 요청의 답만 쓴다.
  const requestRef = useRef(0);

  const reload = useCallback(async () => {
    const request = ++requestRef.current;
    if (!target) return;

    try {
      const data = await listOrderHistory({
        walletId: target.walletId,
        exchangeCoinId: target.exchangeCoinId,
        status,
        size: PAGE_SIZE,
      });
      if (request !== requestRef.current) return;
      setPage({ target, items: data.content, nextCursor: data.nextCursor, hasNext: data.hasNext });
      setError("");
    } catch (cause) {
      if (request === requestRef.current) setError(toReadableError(cause));
    }
  }, [status, target]);

  useEffect(() => {
    void reload();
  }, [reload]);

  const current = page !== null && page.target === target ? page : null;

  const loadMore = async () => {
    if (!current?.hasNext || current.nextCursor === null || isLoadingMore) return;

    const request = ++requestRef.current;
    setIsLoadingMore(true);
    try {
      const data = await listOrderHistory({
        walletId: current.target.walletId,
        exchangeCoinId: current.target.exchangeCoinId,
        status,
        cursorOrderId: current.nextCursor,
        size: PAGE_SIZE,
      });
      if (request !== requestRef.current) return;
      setPage({
        target: current.target,
        items: [...current.items, ...data.content],
        nextCursor: data.nextCursor,
        hasNext: data.hasNext,
      });
      setError("");
    } catch (cause) {
      if (request === requestRef.current) setError(toReadableError(cause));
    } finally {
      setIsLoadingMore(false);
    }
  };

  return {
    items: current?.items ?? [],
    hasNext: current?.hasNext ?? false,
    isLoaded: target === null || current !== null,
    isLoadingMore,
    error,
    reload,
    loadMore,
  };
}

export type OrderList = ReturnType<typeof useOrderList>;
