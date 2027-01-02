import { useCallback, useEffect, useRef, useState } from "react";
import { getTransferHistory, type TransferHistoryItem, type TransferType } from "@/lib/api/transfer-api";

const PAGE_SIZE = 20;

export type TransferFilter = "ALL" | TransferType;

interface TransferPage {
  /** 어느 지갑의 무엇을 거른 목록인지. 거래소나 거르기를 바꾼 직후 이전 내역이 비치지 않게 한다. */
  walletId: number;
  filter: TransferFilter;
  /** 못 받아왔으면 null */
  items: TransferHistoryItem[] | null;
  /** 더 볼 내역이 없으면 null */
  nextCursor: number | null;
  more: "idle" | "loading" | "failed";
}

async function fetchPage(walletId: number, filter: TransferFilter, cursorTransferId?: number) {
  const data = await getTransferHistory(walletId, {
    type: filter === "ALL" ? undefined : filter,
    cursorTransferId,
    size: PAGE_SIZE,
  });
  return { items: data.content, nextCursor: data.hasNext ? data.nextCursor : null };
}

/** 한 지갑의 이체 내역. 최근 것부터 스무 개씩 받는다. */
export function useTransferHistory(walletId: number | null, filter: TransferFilter) {
  const [page, setPage] = useState<TransferPage | null>(null);
  // 거래소를 빠르게 옮기면 먼저 보낸 요청이 늦게 돌아올 수 있다. 마지막으로 연 목록의 답만 쓴다.
  const requestRef = useRef(0);

  const reload = useCallback(() => {
    const request = ++requestRef.current;
    if (walletId === null) return;

    fetchPage(walletId, filter)
      .catch(() => ({ items: null, nextCursor: null }))
      .then((first) => {
        if (request === requestRef.current) setPage({ walletId, filter, ...first, more: "idle" });
      });
  }, [walletId, filter]);

  useEffect(() => {
    reload();
  }, [reload]);

  const current = page !== null && page.walletId === walletId && page.filter === filter ? page : null;

  const loadMore = useCallback(() => {
    if (!current?.items || current.nextCursor === null || current.more === "loading") return;

    const request = requestRef.current;
    const update = (change: (prev: TransferPage) => Partial<TransferPage>) => {
      if (request === requestRef.current) setPage((prev) => prev && { ...prev, ...change(prev) });
    };

    update(() => ({ more: "loading" }));
    fetchPage(current.walletId, current.filter, current.nextCursor).then(
      // 기다리는 사이 새 출금이 맨 앞에 들어왔을 수 있어 지금 목록 뒤에 붙인다.
      ({ items, nextCursor }) =>
        update((prev) => ({ items: [...(prev.items ?? []), ...items], nextCursor, more: "idle" })),
      () => update(() => ({ more: "failed" })),
    );
  }, [current]);

  /** 방금 마친 출금을 맨 앞에 넣는다. 다른 지갑이나 입금만 보고 있으면 아무것도 하지 않는다. */
  const addWithdrawal = useCallback((fromWalletId: number, item: TransferHistoryItem) => {
    setPage((prev) =>
      prev?.items && prev.walletId === fromWalletId && prev.filter !== "DEPOSIT"
        ? { ...prev, items: [item, ...prev.items] }
        : prev,
    );
  }, []);

  const retry = () => {
    setPage(null);
    reload();
  };

  return {
    items: current?.items ?? [],
    isLoading: walletId !== null && current === null,
    isFailed: current !== null && current.items === null,
    hasNext: current !== null && current.nextCursor !== null,
    more: current?.more ?? "idle",
    loadMore,
    addWithdrawal,
    retry,
  };
}

export type TransferHistory = ReturnType<typeof useTransferHistory>;
