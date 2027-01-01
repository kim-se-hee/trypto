import { useCallback, useEffect, useRef, useState } from "react";
import { getOrderAvailability } from "@/lib/api/order-api";
import { toReadableError } from "@/lib/api/types";
import type { OrderTargetIds } from "@/lib/api/id-mapping";
import type { UserEvent } from "@/lib/api/websocket";

const NONE = { buy: 0, sell: 0 };

/** 지금 살 수 있는 금액과 팔 수 있는 수량. */
export function useOrderAvailability(target: OrderTargetIds | null, filledEvent: UserEvent | null) {
  // 어느 코인의 값인지 함께 담는다. 코인을 옮긴 직후 이전 코인의 수량이 비치지 않게 한다.
  const [loaded, setLoaded] = useState<{
    target: OrderTargetIds;
    available: { buy: number; sell: number };
    error: string;
  } | null>(null);

  // 연달아 물으면 먼저 보낸 요청이 늦게 돌아올 수 있다. 마지막으로 보낸 요청의 답만 쓴다.
  const requestRef = useRef(0);

  const reload = useCallback(() => {
    const request = ++requestRef.current;
    if (!target) return;

    Promise.all([
      getOrderAvailability(target.walletId, target.exchangeCoinId, "BUY"),
      getOrderAvailability(target.walletId, target.exchangeCoinId, "SELL"),
    ])
      .then(([buy, sell]) => {
        if (request !== requestRef.current) return;
        setLoaded({ target, available: { buy: buy.available, sell: sell.available }, error: "" });
      })
      .catch((cause: unknown) => {
        if (request !== requestRef.current) return;
        setLoaded({ target, available: NONE, error: toReadableError(cause) });
      });
  }, [target]);

  useEffect(() => {
    reload();
  }, [reload]);

  // 체결 알림은 잔고가 저장된 뒤에 온다. 같은 지갑의 체결이면 어느 코인이든 쓸 수 있는 돈이 달라진다.
  useEffect(() => {
    if (target && filledEvent?.walletId === target.walletId) reload();
  }, [filledEvent, target, reload]);

  const current = loaded !== null && loaded.target === target ? loaded : null;
  return {
    available: current?.available ?? NONE,
    isLoading: target !== null && current === null,
    error: current?.error ?? "",
    reload,
  };
}
