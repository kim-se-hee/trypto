import { useState, useMemo, useEffect, useCallback, useRef } from "react";
import { useLocation, useNavigate, useSearchParams } from "react-router-dom";
import { AppShell } from "@/components/layout/AppShell";
import { CoinDetailHeader } from "@/components/market/CoinDetailHeader";
import { CoinSearchInput } from "@/components/market/CoinSearchInput";
import { CoinTable, type CoinSortKey } from "@/components/market/CoinTable";
import { CandleChartPanel } from "@/components/market/CandleChartPanel";
import { NoRoundPrompt } from "@/components/market/NoRoundPrompt";
import { OrderForm } from "@/components/market/OrderForm";
import { OrderHistoryPanel, type OrderHistoryTab } from "@/components/market/OrderHistoryPanel";
import { EmergencyFundingCard } from "@/components/round/EmergencyFundingCard";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { SegmentedControl } from "@/components/ui/segmented-control";
import { useRound } from "@/contexts/RoundContext";
import { useAuth } from "@/contexts/AuthContext";
import { useLoginPrompt } from "@/contexts/LoginPromptContext";
import { EXCHANGES } from "@/lib/types/coins";
import { formatPrice } from "@/lib/formatters";
import { cn } from "@/lib/utils";
import { isChosungQuery, toChosung, toJamo } from "@/lib/hangul";
import {
  resolveOrderTargetIds,
  type OrderTargetFailure,
  type OrderTargetIds,
  type OrderTargetResult,
} from "@/lib/api/id-mapping";
import type { OrderSide, PlaceOrderResult } from "@/lib/api/order-api";
import { useExchangeCoins } from "@/hooks/useExchangeCoins";
import { useIsNarrow } from "@/hooks/useMediaQuery";
import { useOrderAvailability } from "@/hooks/useOrderAvailability";
import { useOrderList } from "@/hooks/useOrderList";
import { useTickers } from "@/hooks/useTickers";
import { useUserEvents } from "@/hooks/useUserEvents";
import { useSort, type SortDir } from "@/hooks/useSort";
import type { UserEvent } from "@/lib/api/websocket";
import type { CoinData } from "@/lib/types/coins";

type FilterType = "all" | "rising" | "falling";

const FILTERS: { value: FilterType; label: string }[] = [
  { value: "all", label: "전체" },
  { value: "rising", label: "상승" },
  { value: "falling", label: "하락" },
];

export function MarketPage() {
  const [searchParams, setSearchParams] = useSearchParams();
  const navigate = useNavigate();
  const location = useLocation();
  const isNarrow = useIsNarrow();
  const { user, isAuthenticated, isAuthLoading } = useAuth();
  const { promptLogin } = useLoginPrompt();
  const { activeRound, isRoundLoading, chargeEmergencyFunding, getWalletId } = useRound();

  const [orderFilledEvent, setOrderFilledEvent] = useState<UserEvent | null>(null);
  const handleOrderFilled = useCallback((event: UserEvent) => {
    setOrderFilledEvent(event);
  }, []);
  useUserEvents({ userId: user?.userId ?? null, onOrderFilled: handleOrderFilled });

  const selectedExchangeKey = searchParams.get("exchange") ?? EXCHANGES[0].key;
  const exchange = useMemo(
    () => EXCHANGES.find((e) => e.key === selectedExchangeKey) ?? EXCHANGES[0],
    [selectedExchangeKey],
  );

  const [searchQuery, setSearchQuery] = useState("");
  const [filter, setFilter] = useState<FilterType>("all");
  // 고른 코인은 주소에 둔다. 좁은 화면에서 코인 상세로 들어갔다가 뒤로 가기로 목록에 돌아올 수 있어야 한다.
  const chosenSymbol = searchParams.get("coin");
  // 넓은 화면은 고르기 전에도 차트와 주문 칸을 채워 둔다. 어느 거래소에서 정한 것인지 함께 담아
  // 거래소가 바뀌면 이전 것이 저절로 무효가 되게 한다.
  const [fallback, setFallback] = useState<{ exchangeKey: string; symbol: string } | null>(null);
  const fallbackSymbol = fallback?.exchangeKey === exchange.key ? fallback.symbol : null;
  const listScrollRef = useRef(0);

  // 정적 API로 코인 목록 조회
  const { coins: staticCoins, loading } = useExchangeCoins(exchange.id);

  // 실시간 티커 연동
  const coins = useTickers({
    exchangeId: exchange.id,
    initialCoins: staticCoins,
  });

  // 코인 이름의 초성·자모는 시세가 갱신돼도 변하지 않는다. 목록을 받아올 때 한 번만 풀어 둔다.
  const searchIndex = useMemo(() => {
    const index = new Map<string, { chosung: string; jamo: string }>();
    staticCoins.forEach((coin) => {
      index.set(coin.symbol, {
        chosung: toChosung(coin.name).toLowerCase(),
        jamo: toJamo(coin.name).toLowerCase(),
      });
    });
    return index;
  }, [staticCoins]);

  const filteredCoins = useMemo(() => {
    let filtered = coins;

    const query = searchQuery.trim().toLowerCase();
    if (query) {
      const chosungQuery = isChosungQuery(query);
      const jamoQuery = toJamo(query);
      filtered = filtered.filter((coin) => {
        if (coin.symbol.toLowerCase().includes(query)) return true;

        const index = searchIndex.get(coin.symbol);
        if (!index) return false;

        // 자음만 친 'ㅂㅌ' 은 이름 원문에 없는 글자다. 초성을 앞에서부터 맞춘다.
        // 그 밖의 입력은 조합 중이든 완성됐든 자모로 풀어서 부분 일치를 본다.
        return chosungQuery
          ? index.chosung.startsWith(query)
          : index.jamo.includes(jamoQuery);
      });
    }

    switch (filter) {
      case "rising":
        filtered = filtered.filter((c) => c.changeRate > 0);
        break;
      case "falling":
        filtered = filtered.filter((c) => c.changeRate < 0);
        break;
    }

    return filtered;
  }, [coins, searchIndex, searchQuery, filter]);

  const comparator = useCallback((key: CoinSortKey, dir: SortDir) => {
    return (a: CoinData, b: CoinData) => {
      let cmp = 0;
      switch (key) {
        case "name": cmp = a.symbol.localeCompare(b.symbol); break;
        case "price": cmp = a.currentPrice - b.currentPrice; break;
        case "change": cmp = a.changeRate - b.changeRate; break;
        case "volume": cmp = a.volume - b.volume; break;
      }
      return dir === "asc" ? cmp : -cmp;
    };
  }, []);

  const { sorted: sortedCoins, sortKey, sortDir, handleSort } = useSort<CoinData, CoinSortKey>({
    items: filteredCoins,
    defaultKey: "volume",
    comparator,
  });

  // 아직 고른 코인이 없으면 지금 목록 맨 위 코인을 한 번만 골라 고정한다. 순위가 바뀔 때마다 맨 위를
  // 따라가면 주문을 넣던 코인이 도중에 다른 코인으로 바뀌고 입력한 값도 지워진다.
  // 검색으로 좁혀진 목록이 아니라 걸러내기 전 전체 목록을 화면과 같은 기준으로 세워 고른다.
  if (fallbackSymbol === null && coins.length > 0) {
    const topCoin = sortKey ? [...coins].sort(comparator(sortKey, sortDir))[0] : coins[0];
    setFallback({ exchangeKey: exchange.key, symbol: topCoin.symbol });
  }

  const selectedCoin = useMemo(() => {
    const chosen = coins.find((coin) => coin.symbol === chosenSymbol);
    // 좁은 화면에서는 코인을 골라야 상세가 열린다.
    return chosen ?? (isNarrow ? undefined : coins.find((coin) => coin.symbol === fallbackSymbol));
  }, [coins, chosenSymbol, fallbackSymbol, isNarrow]);

  const handleCoinSelect = useCallback(
    (symbol: string) =>
      setSearchParams(
        { exchange: exchange.key, coin: symbol },
        { replace: !isNarrow, state: { fromList: isNarrow } },
      ),
    [exchange.key, isNarrow, setSearchParams],
  );

  // 목록에서 들어왔으면 뒤로 가기와 같게 움직인다. 주소를 바로 열었다면 돌아갈 곳이 없으므로 목록을 연다.
  const handleBackToList = () => {
    if (location.state?.fromList) navigate(-1);
    else setSearchParams({ exchange: exchange.key }, { replace: true });
  };

  // 해석 결과에 어느 코인의 것인지를 함께 담는다. 그래야 다른 코인으로 옮긴 직후
  // 아직 해석이 끝나지 않은 사이에 이전 코인의 주문 대상이 그대로 쓰이는 일이 없다.
  const [resolved, setResolved] = useState<{ target: string; result: OrderTargetResult } | null>(null);
  const selectedCoinSymbol = selectedCoin?.symbol ?? null;
  const orderTargetKey = selectedCoinSymbol ? `${exchange.key}:${selectedCoinSymbol}` : null;

  useEffect(() => {
    if (!selectedCoinSymbol || !orderTargetKey) return;

    let cancelled = false;
    void resolveOrderTargetIds(exchange.key, selectedCoinSymbol, getWalletId).then((result) => {
      if (!cancelled) setResolved({ target: orderTargetKey, result });
    });
    return () => { cancelled = true; };
  }, [exchange.key, selectedCoinSymbol, orderTargetKey, getWalletId]);

  const orderTarget = resolved?.target === orderTargetKey ? resolved.result : null;
  const orderTargetIds = orderTarget?.ok ? orderTarget.ids : null;
  // 로그인하지 않았으면 지갑이 없어 해석은 NO_ROUND 로 떨어진다. 라운드를 시작하라고 안내할 자리가
  // 아니라 로그인을 물어볼 자리이므로 여기서 가른다.
  const orderTargetFailure: OrderTargetFailure | null =
    isAuthLoading || isRoundLoading
      ? null
      : !isAuthenticated
        ? "UNAUTHENTICATED"
        : orderTarget && !orderTarget.ok
          ? orderTarget.reason
          : null;
  const needsLogin = orderTargetFailure === "UNAUTHENTICATED";
  const hasNoRound = orderTargetFailure === "NO_ROUND";

  const availability = useOrderAvailability(orderTargetIds, orderFilledEvent);
  const pendingOrders = useOrderList(orderTargetIds, "PENDING");
  const filledOrders = useOrderList(orderTargetIds, "FILLED");
  const { reload: reloadAvailability } = availability;
  const { reload: reloadPending } = pendingOrders;
  const { reload: reloadFilled } = filledOrders;

  const reloadOrders = useCallback(() => {
    void reloadPending();
    void reloadFilled();
  }, [reloadPending, reloadFilled]);

  // 체결되면 미체결 목록에서 빠지고 체결 목록에 들어간다. 알림에는 목록에 적을 값이 다 없어 다시 받는다.
  const walletId = orderTargetIds?.walletId ?? null;
  useEffect(() => {
    if (orderFilledEvent && orderFilledEvent.walletId === walletId) reloadOrders();
  }, [orderFilledEvent, walletId, reloadOrders]);

  // 어느 코인에서 고른 것인지 함께 담는다. 코인을 옮기면 저절로 '아직 안 정함'으로 돌아간다.
  const [historyChoice, setHistoryChoice] = useState<{
    target: OrderTargetIds | null;
    tab: OrderHistoryTab;
  } | null>(null);
  const historyTab = historyChoice?.target === orderTargetIds ? historyChoice.tab : null;
  const handleHistoryTabChange = (tab: OrderHistoryTab) => setHistoryChoice({ target: orderTargetIds, tab });

  const [side, setSide] = useState<OrderSide>("BUY");
  const [isSheetOpen, setIsSheetOpen] = useState(false);

  // 방금 넣은 주문이 보이는 쪽으로 내역을 넘긴다.
  const handleOrdered = (result: PlaceOrderResult) => {
    handleHistoryTabChange(result.status === "FILLED" ? "filled" : "pending");
    reloadAvailability();
    reloadOrders();
  };

  const handleCharge = async (exchangeId: number, amount: number) => {
    const succeeded = await chargeEmergencyFunding(exchangeId, amount);
    if (succeeded) reloadAvailability();
    return succeeded;
  };

  const handleExchangeChange = (key: string) => {
    setSearchParams({ exchange: key });
    setSearchQuery("");
    setFilter("all");
    listScrollRef.current = 0;
  };

  const openSheet = (nextSide: OrderSide) => {
    setSide(nextSide);
    setIsSheetOpen(true);
  };

  const exchangeTabs = (
    <SegmentedControl
      label="거래소"
      tone="brand"
      fullWidth
      size={isNarrow ? "lg" : "sm"}
      className={cn("shrink-0", isNarrow && "bg-card")}
      itemClassName={isNarrow ? "px-0" : "h-9 px-0 text-[15px]"}
      items={EXCHANGES.map(({ key, name }) => ({ value: key, label: name }))}
      value={exchange.key}
      onChange={handleExchangeChange}
    />
  );

  const fundingCard = activeRound && activeRound.emergencyFundingLimit > 0 && (
    <EmergencyFundingCard
      round={activeRound}
      onCharge={handleCharge}
      compact={isNarrow}
      className={isNarrow ? "shrink-0" : undefined}
    />
  );

  const coinList = (
    <>
      <div className={cn("flex shrink-0 items-center gap-2", isNarrow ? "px-1 pb-2" : "pt-2.5 pb-2")}>
        <CoinSearchInput value={searchQuery} onChange={setSearchQuery} />
        <SegmentedControl
          label="오르내림"
          size={isNarrow ? "lg" : "xs"}
          itemClassName={isNarrow ? "px-2.5 text-sm" : undefined}
          className="shrink-0"
          items={FILTERS}
          value={filter}
          onChange={setFilter}
        />
      </div>
      <CoinTable
        key={exchange.key}
        coins={sortedCoins}
        baseCurrency={exchange.baseCurrency}
        sortKey={sortKey}
        sortDir={sortDir}
        onSort={handleSort}
        selectedSymbol={selectedCoin?.symbol ?? null}
        onSelect={handleCoinSelect}
        compact={isNarrow}
        scrollOffsetRef={listScrollRef}
        emptyNotice={
          <div className="px-6 py-20 text-center">
            {loading ? (
              <p className="text-sm font-medium text-muted-foreground">코인 목록을 불러오는 중입니다.</p>
            ) : (
              <>
                <p className="text-base font-bold">
                  {searchQuery.trim() ? "검색 결과가 없습니다" : "보여 줄 코인이 없습니다"}
                </p>
                {searchQuery.trim() && (
                  <p className="mt-1 text-sm font-medium text-muted-foreground">
                    {exchange.name}에 있는 코인만 나옵니다.
                  </p>
                )}
              </>
            )}
          </div>
        }
      />
    </>
  );

  const orderForm = selectedCoin && (
    <OrderForm
      exchange={exchange}
      coin={selectedCoin}
      side={side}
      onSideChange={setSide}
      target={orderTargetIds}
      failure={orderTargetFailure}
      available={availability.available}
      isAvailabilityLoading={availability.isLoading}
      availabilityError={availability.error}
      filledOrder={orderFilledEvent}
      onOrdered={handleOrdered}
      onRequireLogin={() => {
        setIsSheetOpen(false);
        promptLogin();
      }}
      onClose={isNarrow ? () => setIsSheetOpen(false) : undefined}
    />
  );

  const history = (
    <OrderHistoryPanel
      coinSymbol={selectedCoin?.symbol ?? ""}
      baseCurrency={exchange.baseCurrency}
      walletId={walletId}
      pending={pendingOrders}
      filled={filledOrders}
      tab={historyTab}
      onTabChange={handleHistoryTabChange}
      onCanceled={() => {
        reloadAvailability();
        reloadOrders();
      }}
      needsLogin={needsLogin}
      compact={isNarrow}
      className={isNarrow ? "mx-3.5 my-3" : "max-h-[300px]"}
    />
  );

  if (isNarrow && selectedCoin) {
    return (
      <AppShell isDetail>
        <main className="flex min-h-dvh flex-col">
          <CoinDetailHeader coin={selectedCoin} baseCurrency={exchange.baseCurrency} onBack={handleBackToList} />
          <CandleChartPanel
            key={exchange.key}
            exchange={exchange}
            coin={selectedCoin}
            compact
            className="mx-3.5 min-h-[420px] flex-1"
          />
          {history}
          <div className="sticky bottom-0 z-30 rounded-t-[26px] border-t border-border bg-card px-4 pt-3 pb-[max(1.375rem,env(safe-area-inset-bottom))]">
            {hasNoRound ? (
              <div className="px-1 pt-1">
                <NoRoundPrompt />
              </div>
            ) : (
              <div className="grid grid-cols-[1fr_1.7fr] gap-2.5">
                <Button variant="outline" size="lg" onClick={() => openSheet("SELL")}>
                  매도
                </Button>
                <Button size="lg" onClick={() => openSheet("BUY")}>
                  매수
                </Button>
              </div>
            )}
          </div>

          <Dialog open={isSheetOpen && !hasNoRound} onOpenChange={setIsSheetOpen}>
            <DialogContent
              showCloseButton={false}
              aria-describedby={undefined}
              className="gap-0 pt-5"
              // 열자마자 입력칸에 초점이 가면 키보드가 올라와 창을 가린다.
              onOpenAutoFocus={(event) => event.preventDefault()}
            >
              <DialogTitle className="mx-1 mb-3 flex items-baseline gap-2 pr-0 text-lg">
                {selectedCoin.name}
                <span className="text-[15px] font-semibold tracking-normal text-muted-foreground">
                  {formatPrice(selectedCoin.currentPrice, exchange.baseCurrency)} {exchange.baseCurrency}
                </span>
              </DialogTitle>
              {orderForm}
            </DialogContent>
          </Dialog>
        </main>
      </AppShell>
    );
  }

  if (isNarrow) {
    return (
      <AppShell>
        {/* 목록만 안에서 스크롤하고 거래소와 검색은 늘 보이게, 머리말과 아래 메뉴를 뺀 높이에 맞춘다 */}
        <main className="flex h-[calc(100dvh-3.8125rem-5rem-env(safe-area-inset-bottom))] min-h-[420px] flex-col gap-2.5 px-3.5 pt-1">
          <h1 className="sr-only">마켓</h1>
          {exchangeTabs}
          {fundingCard}
          <section
            aria-label="코인 목록"
            className="panel -mb-6 flex min-h-0 flex-1 flex-col overflow-hidden px-2 pt-3 pb-5"
          >
            {coinList}
          </section>
        </main>
      </AppShell>
    );
  }

  return (
    <AppShell>
      <main className="grid grid-cols-[minmax(0,1fr)_330px] gap-3.5 p-3.5 xl:h-[calc(100dvh-4rem)] xl:min-h-[836px] xl:grid-cols-[464px_minmax(0,1fr)_330px] xl:grid-rows-[minmax(0,1fr)]">
        <section
          aria-label="코인 목록"
          className="panel order-last col-span-full flex h-[600px] min-h-0 flex-col overflow-hidden px-3 pt-3.5 xl:order-none xl:col-span-1 xl:h-auto"
        >
          {exchangeTabs}
          {coinList}
        </section>

        <div className="flex min-h-0 min-w-0 flex-col gap-3.5">
          {selectedCoin ? (
            <CandleChartPanel
              key={exchange.key}
              exchange={exchange}
              coin={selectedCoin}
              className="min-h-[480px] flex-1 xl:min-h-[400px]"
            />
          ) : (
            <section aria-label="차트" className="panel min-h-[480px] flex-1 xl:min-h-[400px]" />
          )}
          {history}
        </div>

        <div className="flex min-h-0 flex-col gap-3.5">
          <section aria-label="주문" className="panel px-4 pt-3.5 pb-2.5">
            {hasNoRound ? (
              <div className="px-1.5 pt-3.5 pb-3">
                <NoRoundPrompt />
              </div>
            ) : (
              orderForm
            )}
          </section>
          {fundingCard && <div className="pt-11 xl:mt-auto">{fundingCard}</div>}
          <p className="mx-1.5 text-xs leading-[1.45] text-subtle-foreground">
            시세 데이터는 모의투자용이며 실제 시세와 다를 수 있습니다.
          </p>
        </div>
      </main>
    </AppShell>
  );
}
