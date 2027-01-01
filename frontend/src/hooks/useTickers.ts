import { useEffect, useMemo, useState } from "react";
import {
  connect,
  subscribeTickers,
  isConnected,
  type Ticker,
} from "@/lib/api/websocket";
import type { CoinData } from "@/lib/types/coins";

/**
 * 한 거래소의 실시간 시세를 심볼별로 모은다. exchangeId 가 없으면 받지 않는다.
 * symbols 를 주면 그 코인만 담는다. 거래소의 모든 코인 시세가 한 길로 오므로,
 * 몇 개만 보는 화면이 남의 시세 때문에 다시 그려지지 않게 거른다.
 */
export function useTickerMap(exchangeId: number | null, symbols?: ReadonlySet<string>): Map<string, Ticker> {
  const [tickerMap, setTickerMap] = useState<Map<string, Ticker>>(new Map());

  useEffect(() => {
    if (exchangeId === null) return;

    if (!isConnected()) {
      connect();
    }

    const pending = new Map<string, Ticker>();
    let rafId: number | null = null;

    const flush = () => {
      rafId = null;
      if (pending.size === 0) return;
      const drained = new Map(pending);
      pending.clear();
      setTickerMap((prev) => new Map([...prev, ...drained]));
    };

    const onBatch = (tickers: Ticker[]) => {
      tickers.forEach((ticker) => {
        if (!symbols || symbols.has(ticker.symbol)) pending.set(ticker.symbol, ticker);
      });
      if (pending.size > 0 && rafId === null) {
        rafId = requestAnimationFrame(flush);
      }
    };

    const unsubscribe = subscribeTickers(exchangeId, onBatch);

    return () => {
      if (rafId !== null) cancelAnimationFrame(rafId);
      unsubscribe();
      setTickerMap(new Map());
    };
  }, [exchangeId, symbols]);

  return tickerMap;
}

interface UseTickersOptions {
  exchangeId: number;
  initialCoins: CoinData[];
}

export function useTickers({ exchangeId, initialCoins }: UseTickersOptions): CoinData[] {
  const tickerMap = useTickerMap(exchangeId);

  return useMemo(() => {
    if (tickerMap.size === 0) return initialCoins;

    return initialCoins.map((coin) => {
      const live = tickerMap.get(coin.symbol);
      if (!live) return coin;
      return {
        ...coin,
        currentPrice: live.price,
        changeRate: live.changeRate,
        volume: live.quoteTurnover,
        tickedAt: live.timestamp,
      };
    });
  }, [initialCoins, tickerMap]);
}
