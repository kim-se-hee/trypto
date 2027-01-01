import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { getMyHoldings } from "@/lib/api/portfolio-api";
import type { Portfolio } from "@/lib/types/portfolio";
import type { RoundWallet } from "@/lib/types/round";
import { useTickerMap } from "@/hooks/useTickers";
import { useUserEvents } from "@/hooks/useUserEvents";

interface LoadedPortfolio {
  /** 어느 지갑의 것인지. 거래소를 바꾼 직후 이전 지갑의 자산이 비치지 않게 한다. */
  walletId: number;
  /** 못 받아왔으면 null */
  portfolio: Portfolio | null;
}

/** 한 지갑의 잔고와 보유 코인. 현재가는 실시간 시세를 따라 바뀐다. */
export function usePortfolio(wallet: RoundWallet | null, userId: number | null) {
  const [loaded, setLoaded] = useState<LoadedPortfolio | null>(null);
  // 거래소를 빠르게 옮기면 먼저 보낸 요청이 늦게 돌아올 수 있다. 마지막으로 보낸 요청의 답만 쓴다.
  const requestRef = useRef(0);
  const walletId = wallet?.walletId ?? null;

  const reload = useCallback(() => {
    const request = ++requestRef.current;
    if (walletId === null) return;

    getMyHoldings(walletId)
      .then((data) => {
        if (request !== requestRef.current) return;
        setLoaded({
          walletId,
          portfolio: {
            baseCurrency: data.baseCurrencySymbol,
            cash: Number(data.baseCurrencyBalance),
            holdings: data.holdings.map((h) => ({
              coinSymbol: h.coinSymbol,
              coinName: h.coinName,
              quantity: Number(h.quantity),
              avgBuyPrice: Number(h.avgBuyPrice),
              currentPrice: Number(h.currentPrice),
            })),
          },
        });
      })
      .catch(() => {
        if (request !== requestRef.current) return;
        // 이미 보여 주던 것이 있으면 다시 받기에 실패했다고 지우지 않는다.
        setLoaded((prev) => (prev?.walletId === walletId && prev.portfolio ? prev : { walletId, portfolio: null }));
      });
  }, [walletId]);

  useEffect(() => {
    reload();
  }, [reload]);

  // 체결 알림에는 평균매수가와 잔고가 없다. 어느 주문이든 체결되면 다시 받는다.
  useUserEvents({ userId, onOrderFilled: reload });

  const current = loaded !== null && loaded.walletId === walletId ? loaded : null;
  const fetched = current?.portfolio ?? null;

  const symbols = useMemo(() => new Set(fetched?.holdings.map((h) => h.coinSymbol)), [fetched]);
  const tickerMap = useTickerMap(symbols.size > 0 ? (wallet?.exchangeId ?? null) : null, symbols);

  const portfolio = useMemo(() => {
    if (!fetched || tickerMap.size === 0) return fetched;
    return {
      ...fetched,
      holdings: fetched.holdings.map((h) => ({
        ...h,
        currentPrice: tickerMap.get(h.coinSymbol)?.price ?? h.currentPrice,
      })),
    };
  }, [fetched, tickerMap]);

  const retry = () => {
    setLoaded(null);
    reload();
  };

  return { portfolio, isLoading: walletId !== null && current === null, retry };
}
