import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { useTickerMap } from "@/hooks/useTickers";
import { useUserEvents } from "@/hooks/useUserEvents";
import { getExchangeCoins } from "@/lib/api/exchange-api";
import { getWalletBalances } from "@/lib/api/wallet-api";
import { roundQuantity } from "@/lib/order-format";
import type { RoundWallet } from "@/lib/types/round";
import type { Wallet } from "@/lib/types/wallet";

interface LoadedWallet {
  /** 어느 지갑의 것인지. 거래소를 바꾼 직후 이전 지갑의 잔고가 비치지 않게 한다. */
  walletId: number;
  /** 못 받아왔으면 null */
  wallet: Wallet | null;
  /** 받아온 시점에 가지고 있던 코인. 이 코인의 시세만 받는다. */
  heldSymbols: ReadonlySet<string>;
}

const NO_SYMBOLS: ReadonlySet<string> = new Set();

async function fetchWallet({ walletId, exchangeId }: RoundWallet): Promise<LoadedWallet> {
  const [balances, coins] = await Promise.all([getWalletBalances(walletId), getExchangeCoins(exchangeId)]);
  const balanceOf = new Map(balances.balances.map((balance) => [balance.coinId, balance]));

  const assets = coins.map((coin) => ({
    coinId: coin.coinId,
    coinSymbol: coin.coinSymbol,
    coinName: coin.coinName,
    available: Number(balanceOf.get(coin.coinId)?.available ?? 0),
    locked: Number(balanceOf.get(coin.coinId)?.locked ?? 0),
    currentPrice: Number(coin.price),
  }));

  return {
    walletId,
    wallet: {
      walletId,
      baseCurrency: balances.baseCurrencySymbol,
      cash: { available: Number(balances.baseCurrencyAvailable), locked: Number(balances.baseCurrencyLocked) },
      assets,
    },
    heldSymbols: new Set(assets.filter((a) => a.available + a.locked > 0).map((a) => a.coinSymbol)),
  };
}

/** 한 지갑의 잔고와 거래소에 상장된 모든 코인. 가지고 있는 코인의 현재가는 실시간 시세를 따라 바뀐다. */
export function useWallet(roundWallet: RoundWallet | null, userId: number | null) {
  const [loaded, setLoaded] = useState<LoadedWallet | null>(null);
  // 거래소를 빠르게 옮기면 먼저 보낸 요청이 늦게 돌아올 수 있다. 마지막으로 보낸 요청의 답만 쓴다.
  const requestRef = useRef(0);

  const reload = useCallback(() => {
    const request = ++requestRef.current;
    if (!roundWallet) return;

    fetchWallet(roundWallet)
      .then((next) => {
        if (request === requestRef.current) setLoaded(next);
      })
      .catch(() => {
        if (request !== requestRef.current) return;
        const { walletId } = roundWallet;
        // 이미 보여 주던 것이 있으면 다시 받기에 실패했다고 지우지 않는다.
        setLoaded((prev) =>
          prev?.walletId === walletId && prev.wallet ? prev : { walletId, wallet: null, heldSymbols: NO_SYMBOLS },
        );
      });
  }, [roundWallet]);

  useEffect(() => {
    reload();
  }, [reload]);

  // 체결 알림만으로는 어느 코인의 잔고가 얼마나 바뀌었는지 알 수 없다. 어느 주문이든 체결되면 다시 받는다.
  useUserEvents({ userId, onOrderFilled: reload });

  const current = loaded !== null && loaded.walletId === roundWallet?.walletId ? loaded : null;
  const fetched = current?.wallet ?? null;
  const heldSymbols = current?.heldSymbols ?? NO_SYMBOLS;
  const tickerMap = useTickerMap(heldSymbols.size > 0 ? (roundWallet?.exchangeId ?? null) : null, heldSymbols);

  const wallet = useMemo(() => {
    if (!fetched || tickerMap.size === 0) return fetched;
    return {
      ...fetched,
      assets: fetched.assets.map((asset) => {
        const live = tickerMap.get(asset.coinSymbol);
        return live ? { ...asset, currentPrice: live.price } : asset;
      }),
    };
  }, [fetched, tickerMap]);

  /** 출금에 성공하면 다시 받지 않고 그만큼 뺀다. 그사이 다른 거래소로 옮겼으면 아무것도 하지 않는다. */
  const subtract = useCallback((walletId: number, coinId: number, amount: number) => {
    setLoaded((prev) => {
      if (!prev?.wallet || prev.walletId !== walletId) return prev;
      return {
        ...prev,
        wallet: {
          ...prev.wallet,
          assets: prev.wallet.assets.map((asset) =>
            asset.coinId === coinId
              ? { ...asset, available: Math.max(0, roundQuantity(asset.available - amount)) }
              : asset,
          ),
        },
      };
    });
  }, []);

  const retry = () => {
    setLoaded(null);
    reload();
  };

  return { wallet, isLoading: roundWallet !== null && current === null, retry, subtract };
}
