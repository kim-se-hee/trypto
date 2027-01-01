import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { cn } from "@/lib/utils";
import { CoinIcon } from "@/components/ui/CoinIcon";
import { SegmentedControl } from "@/components/ui/segmented-control";
import { ChangeRateBadge } from "@/components/market/ChangeRateBadge";
import { priceTicks, timeTicks } from "@/lib/chart-ticks";
import { formatPrice, formatPriceChange } from "@/lib/formatters";
import { priceChange } from "@/lib/price-step";
import {
  candleTzOffsetMinutes,
  findCandles,
  normalizeCandleTime,
  resolveCandleExchangeCode,
  type CandleInterval,
  type CandleItem,
} from "@/lib/api/candle-api";
import { connect, isConnected, subscribeTickers } from "@/lib/api/websocket";
import { useElementSize } from "@/hooks/useElementSize";
import { priceStepsOf, type CoinData, type Exchange } from "@/lib/types/coins";

interface CandleChartPanelProps {
  exchange: Exchange;
  coin: CoinData;
  /** 좁은 화면의 코인 상세. 코인 이름은 화면 위쪽 줄에 따로 있다. */
  compact?: boolean;
  className?: string;
}

// 아직 못 받아온 구간에서는 늘 같은 빈 배열을 돌려준다. 매번 새 배열을 만들면 이 값을 지켜보는
// 합성 결과가 헛되이 다시 계산된다.
const EMPTY_CANDLES: CandleItem[] = [];

const INTERVAL_OPTIONS: { value: CandleInterval; label: string }[] = [
  { value: "1m", label: "1분" },
  { value: "1h", label: "1시간" },
  { value: "4h", label: "4시간" },
  { value: "1d", label: "일" },
  { value: "1w", label: "주" },
  { value: "1M", label: "월" },
];

// 한 번에 받아오는 봉 개수. 처음 보이는 개수보다 넉넉해야 과거로 끌 때 바로 따라온다.
const FETCH_COUNT = 180;
const DEFAULT_VISIBLE_COUNT = 90;
const COMPACT_VISIBLE_COUNT = 45;
const MIN_VISIBLE_COUNT = 12;
const ZOOM_STEP = 8;
// 보이는 구간의 왼쪽 끝이 이 개수만큼 남았을 때 미리 과거 캔들을 당겨 온다. 벽에 닿기 전에
// 채워 두어야 스와이프가 끊기지 않는다.
const PREFETCH_THRESHOLD = 8;
// 봉이 닫혀도 서버 캔들은 InfluxDB 집계 주기(1분 + 오프셋 10초)만큼 늦게 나온다. 그동안은 실시간
// 시세로 만든 봉이 자리를 지켜야 하므로, 서버가 따라잡을 때까지 몇 개는 들고 있는다.
const LIVE_CANDLE_LIMIT = 4;
const RECONCILE_DELAY_MS = 15_000;

const AXIS_WIDTH = 92;
const PLOT_BOTTOM = 26;
const PRICE_TICK_GAP = 58;
const TIME_TICK_GAP = 56;
/** 현재가 이름표에서 이만큼 안에 있는 가격 글자는 겹친다. */
const TAG_CLEARANCE = 19;

function clamp(value: number, min: number, max: number): number {
  return Math.min(Math.max(value, min), max);
}

function formatCandleTime(time: string, interval: CandleInterval): string {
  const date = new Date(time);
  if (Number.isNaN(date.getTime())) return "-";

  const day = `${String(date.getMonth() + 1).padStart(2, "0")}-${String(date.getDate()).padStart(2, "0")}`;
  if (interval === "1m" || interval === "1h" || interval === "4h") {
    return `${day} ${String(date.getHours()).padStart(2, "0")}:${String(date.getMinutes()).padStart(2, "0")}`;
  }
  return `${date.getFullYear()}-${day}`;
}

// 캔들은 가격만으로 이루어져 있어(거래량 필드가 없다) 실시간 체결가만으로 진행 중인 봉을 만들 수 있다.
function foldTick(liveCandles: CandleItem[], time: string, price: number): CandleItem[] {
  const opened = liveCandles[liveCandles.length - 1];

  if (opened && opened.time === time) {
    const updated: CandleItem = {
      ...opened,
      high: Math.max(opened.high, price),
      low: Math.min(opened.low, price),
      close: price,
    };
    return [...liveCandles.slice(0, -1), updated];
  }

  // 이미 넘어간 봉에 뒤늦게 도착한 체결은 버린다. 닫힌 봉을 다시 열면 서버 집계와 어긋난다.
  if (opened && new Date(time).getTime() < new Date(opened.time).getTime()) {
    return liveCandles;
  }

  const next: CandleItem = { time, open: price, high: price, low: price, close: price };
  return [...liveCandles, next].slice(-LIVE_CANDLE_LIMIT);
}

// 같은 구간을 서버도 갖고 있으면 서버 값이 기준이다. 브라우저는 그 위에 이후 체결만 얹는다.
function mergeLiveCandles(candles: CandleItem[], liveCandles: CandleItem[]): CandleItem[] {
  if (liveCandles.length === 0) return candles;

  const merged = [...candles];
  const lastIndex = merged.length - 1;
  const lastTime =
    lastIndex < 0 ? Number.NEGATIVE_INFINITY : new Date(merged[lastIndex].time).getTime();

  liveCandles.forEach((live) => {
    const liveTime = new Date(live.time).getTime();
    if (liveTime < lastTime) return;

    if (liveTime === lastTime) {
      const server = merged[lastIndex];
      merged[lastIndex] = {
        ...server,
        high: Math.max(server.high, live.high),
        low: Math.min(server.low, live.low),
        close: live.close,
      };
      return;
    }

    merged.push(live);
  });

  return merged;
}

// 재조회로 받은 최신 창(fresh)을 기존 배열에 덮되, 그보다 오래된 과거 구간은 그대로 남긴다.
// 과거를 페이징해 앞에 쌓아 둔 봉이 봉 마감 재조회 때 사라지지 않게 한다.
function mergeReconciled(existing: CandleItem[], fresh: CandleItem[]): CandleItem[] {
  if (fresh.length === 0) return existing;

  const freshStart = new Date(fresh[0].time).getTime();
  const older = existing.filter((candle) => new Date(candle.time).getTime() < freshStart);
  return [...older, ...fresh];
}

export function CandleChartPanel({ exchange, coin, compact = false, className }: CandleChartPanelProps) {
  const { key: exchangeKey, id: exchangeId, baseCurrency } = exchange;
  const defaultVisibleCount = compact ? COMPACT_VISIBLE_COUNT : DEFAULT_VISIBLE_COUNT;

  // 글자와 선 굵기가 화면 폭에 따라 늘거나 줄지 않도록 실제 크기를 재서 그 좌표로 그린다.
  const { ref: chartRef, size } = useElementSize();
  const plotWidth = Math.max(0, size.width - AXIS_WIDTH);
  const plotHeight = Math.max(0, size.height - PLOT_BOTTOM);
  const svgRef = useRef<SVGSVGElement | null>(null);
  const [interval, setInterval] = useState<CandleInterval>("1d");
  // 어느 요청의 결과인지 함께 담아 둔다. 그래야 코인·거래소·주기를 막 바꾼 직후의 '아직 못 받은 상태'를
  // 이펙트에서 비우지 않고 렌더에서 그대로 판단할 수 있다.
  const [loaded, setLoaded] = useState<{ key: string; candles: CandleItem[] } | null>(null);
  const [live, setLive] = useState<{ key: string; candles: CandleItem[] } | null>(null);
  const [visibleCount, setVisibleCount] = useState(defaultVisibleCount);
  const [anchorEndIndex, setAnchorEndIndex] = useState(0);
  const [followingLatest, setFollowingLatest] = useState(true);
  const [hoveredIndex, setHoveredIndex] = useState<number | null>(null);

  const dragStateRef = useRef<{
    startX: number;
    startEndIndex: number;
  } | null>(null);

  // 과거 페이징은 렌더 밖(이벤트 핸들러·비동기 콜백)에서 판단하므로 최신 값을 ref 로 들고 있는다.
  const loadedRef = useRef<{ key: string; candles: CandleItem[] } | null>(null);
  // 더 당겨 올 과거 캔들이 남았는지. 조회 결과가 비면 끝에 다다른 것으로 보고 더는 조회하지 않는다.
  const hasMorePastRef = useRef(true);
  // 같은 구간을 두 번 당겨 오지 않도록 조회가 도는 동안 잠근다.
  const loadingPastRef = useRef(false);

  const requestKey = `${exchangeKey}:${coin.symbol}:${interval}`;

  useEffect(() => {
    loadedRef.current = loaded;
  }, [loaded]);

  const fetchCandles = useCallback(async (): Promise<CandleItem[] | null> => {
    const exchangeCode = resolveCandleExchangeCode(exchangeKey);
    if (!exchangeCode) return null;

    try {
      return await findCandles({
        exchange: exchangeCode,
        coin: coin.symbol,
        interval,
        limit: FETCH_COUNT,
      });
    } catch {
      // 캔들 API 실패 시 빈 상태 유지
      return null;
    }
  }, [coin.symbol, exchangeKey, interval]);

  useEffect(() => {
    let cancelled = false;

    void fetchCandles().then((data) => {
      if (cancelled) return;

      const candles = data ?? EMPTY_CANDLES;
      setLoaded({ key: requestKey, candles });
      // 받아온 개수로 줄이지 않는다. 서버 캔들이 아직 없어도 실시간 봉이 쌓이면 그려야 한다.
      setVisibleCount(defaultVisibleCount);
      setAnchorEndIndex(candles.length);
      setFollowingLatest(true);
      setHoveredIndex(null);
      // 코인·거래소·주기가 바뀌면 과거 페이징 상태를 처음으로 되돌린다.
      hasMorePastRef.current = true;
      loadingPastRef.current = false;
    });

    return () => {
      cancelled = true;
    };
  }, [fetchCandles, defaultVisibleCount, requestKey]);

  // 실시간 체결가를 그 시각이 속한 봉에 접어 넣는다. 시세 목록과 달리 프레임 단위로 합치지 않고
  // 들어오는 체결을 모두 본다. 한 프레임 안의 체결을 버리면 그 봉의 고가·저가가 얕아진다.
  useEffect(() => {
    if (!isConnected()) {
      connect();
    }

    const offsetMinutes = candleTzOffsetMinutes(resolveCandleExchangeCode(exchangeKey) ?? "");

    const unsubscribe = subscribeTickers(exchangeId, (tickers) => {
      const ticker = tickers.find((item) => item.symbol === coin.symbol);
      if (!ticker || !Number.isFinite(ticker.price) || ticker.price <= 0) return;

      const time = normalizeCandleTime(
        new Date(ticker.timestamp).toISOString(),
        interval,
        offsetMinutes,
      );
      setLive((previous) => {
        const opened = previous?.key === requestKey ? previous.candles : EMPTY_CANDLES;
        return { key: requestKey, candles: foldTick(opened, time, ticker.price) };
      });
    });

    return unsubscribe;
  }, [coin.symbol, exchangeId, exchangeKey, interval, requestKey]);

  const candles = loaded?.key === requestKey ? loaded.candles : EMPTY_CANDLES;
  const liveCandles = live?.key === requestKey ? live.candles : EMPTY_CANDLES;
  const loading = loaded?.key !== requestKey;

  const mergedCandles = useMemo(
    () => mergeLiveCandles(candles, liveCandles),
    [candles, liveCandles],
  );

  // 최신 봉을 따라가는 중이면 오른쪽 끝은 늘 마지막 봉이다. 과거를 보는 중이면 사용자가 멈춘 자리에 머문다.
  const endIndex = followingLatest
    ? mergedCandles.length
    : Math.min(anchorEndIndex, mergedCandles.length);

  // 봉이 새로 열렸다는 건 직전 봉이 닫혔다는 뜻이다. 서버 집계가 끝날 즈음 다시 조회해서
  // 브라우저가 만들어 둔 봉을 서버 값으로 바꾼다. 보고 있는 구간은 건드리지 않는다.
  const openedBucket = liveCandles.length > 0 ? liveCandles[liveCandles.length - 1].time : null;

  useEffect(() => {
    if (!openedBucket) return;

    let cancelled = false;
    const timer = window.setTimeout(() => {
      void fetchCandles().then((data) => {
        if (cancelled || !data || data.length === 0) return;
        // 통째로 갈아끼우면 앞에 쌓아 둔 과거 구간이 사라진다. 최신 창만 서버 값으로 덮는다.
        setLoaded((previous) => {
          if (!previous || previous.key !== requestKey) return { key: requestKey, candles: data };
          return { key: requestKey, candles: mergeReconciled(previous.candles, data) };
        });
      });
    }, RECONCILE_DELAY_MS);

    return () => {
      cancelled = true;
      window.clearTimeout(timer);
    };
  }, [fetchCandles, openedBucket, requestKey]);

  const visibleStartIndex = useMemo(() => {
    const safeVisibleCount = Math.min(visibleCount, mergedCandles.length);
    return Math.max(0, endIndex - safeVisibleCount);
  }, [mergedCandles.length, endIndex, visibleCount]);

  const visibleCandles = useMemo(() => {
    return mergedCandles.slice(visibleStartIndex, endIndex);
  }, [mergedCandles, endIndex, visibleStartIndex]);

  const chartData = useMemo(() => {
    if (visibleCandles.length === 0 || plotWidth === 0 || plotHeight === 0) return null;

    const minPrice = Math.min(...visibleCandles.map((candle) => candle.low));
    const maxPrice = Math.max(...visibleCandles.map((candle) => candle.high));
    const range = maxPrice - minPrice || maxPrice * 0.02 || 1;
    const paddedMin = Math.max(0, minPrice - range * 0.06);
    const paddedMax = maxPrice + range * 0.06;
    const slotWidth = plotWidth / visibleCandles.length;

    return {
      slotWidth,
      candleWidth: clamp(slotWidth * 0.7, 1, 18),
      paddedMin,
      paddedMax,
      getX: (index: number) => (index + 0.5) * slotWidth,
      getY: (price: number) => (1 - (price - paddedMin) / (paddedMax - paddedMin)) * plotHeight,
      yTicks: priceTicks(paddedMin, paddedMax, Math.max(2, Math.floor(plotHeight / PRICE_TICK_GAP))),
      xTicks: timeTicks(
        visibleCandles.map((candle) => candle.time),
        interval,
        Math.ceil(TIME_TICK_GAP / slotWidth),
      ),
    };
  }, [interval, plotHeight, plotWidth, visibleCandles]);

  const hoveredCandle = hoveredIndex !== null ? visibleCandles[hoveredIndex] : undefined;
  // 시가·고가·저가·종가 줄은 커서를 올린 봉을 보여 주고, 올리지 않았으면 가장 최근 봉을 보여 준다.
  const describedCandle = hoveredCandle ?? mergedCandles[mergedCandles.length - 1];

  // 왼쪽 끝에 다가가면 가장 오래된 봉을 커서로 삼아 그 이전 구간을 서버에서 당겨 와 앞에 이어 붙인다.
  // 앞에 끼워 넣은 만큼 기존 인덱스가 전부 밀리므로, 보이던 구간이 그대로 유지되도록 기준 인덱스도 함께 민다.
  const loadPast = useCallback(async () => {
    if (loadingPastRef.current || !hasMorePastRef.current) return;

    const current = loadedRef.current;
    if (!current || current.key !== requestKey || current.candles.length === 0) return;

    const exchangeCode = resolveCandleExchangeCode(exchangeKey);
    if (!exchangeCode) return;

    loadingPastRef.current = true;
    const oldest = current.candles[0];

    try {
      const older = await findCandles({
        exchange: exchangeCode,
        coin: coin.symbol,
        interval,
        limit: FETCH_COUNT,
        cursor: oldest.time,
      });

      // 조회가 도는 사이 코인·거래소·주기가 바뀌었으면 그 결과는 버린다.
      if (loadedRef.current?.key !== requestKey) return;

      const oldestTime = new Date(oldest.time).getTime();
      const fresh = older.filter((candle) => new Date(candle.time).getTime() < oldestTime);

      if (fresh.length === 0) {
        // 더 오래된 봉이 없다. 끝에 다다랐으니 더는 조회하지 않는다.
        hasMorePastRef.current = false;
        return;
      }

      setLoaded((previous) => {
        if (!previous || previous.key !== requestKey) return previous;
        return { key: requestKey, candles: [...fresh, ...previous.candles] };
      });
      setAnchorEndIndex((previous) => previous + fresh.length);
      // 드래그 도중에 끼어들면 드래그 기준점도 같은 만큼 밀어야 손끝과 화면이 어긋나지 않는다.
      if (dragStateRef.current) {
        dragStateRef.current.startEndIndex += fresh.length;
      }
    } catch {
      // 과거 캔들 조회 실패 시 다음 스와이프에서 다시 시도한다.
    } finally {
      loadingPastRef.current = false;
    }
  }, [coin.symbol, exchangeKey, interval, requestKey]);

  // 휠 이벤트 리스너가 이 둘을 붙잡고 있다. 매 렌더마다 새로 만들면 리스너를 그때마다
  // 다시 등록해야 하므로, 실제로 쓰는 값이 바뀔 때만 새로 만든다.
  // 오른쪽 끝까지 밀면 다시 최신 봉을 따라간다. 그 전까지는 사용자가 세운 자리를 지킨다.
  const moveViewport = useCallback(
    (nextEndIndex: number) => {
      const totalCount = mergedCandles.length;
      const safeVisibleCount = Math.min(visibleCount, totalCount);
      const bounded = clamp(nextEndIndex, safeVisibleCount, totalCount);

      setAnchorEndIndex(bounded);
      setFollowingLatest(bounded >= totalCount);

      // 보이는 구간의 왼쪽 끝이 문턱 안으로 들어오면 미리 과거 캔들을 당겨 온다.
      if (bounded - safeVisibleCount <= PREFETCH_THRESHOLD) {
        void loadPast();
      }
    },
    [visibleCount, mergedCandles.length, loadPast],
  );

  const zoomTo = useCallback(
    (nextVisibleCount: number, anchorGlobalIndex?: number) => {
      const totalCount = mergedCandles.length;
      const boundedVisibleCount = clamp(nextVisibleCount, MIN_VISIBLE_COUNT, totalCount);
      const previousVisibleCount = Math.min(visibleCount, totalCount);
      const previousStartIndex = Math.max(0, endIndex - previousVisibleCount);
      const fallbackAnchor = previousStartIndex + Math.floor(previousVisibleCount / 2);
      const anchorIndex = clamp(
        anchorGlobalIndex ?? fallbackAnchor,
        0,
        Math.max(totalCount - 1, 0),
      );
      const ratio =
        previousVisibleCount <= 1 ? 1 : (anchorIndex - previousStartIndex) / previousVisibleCount;
      const nextStartIndex = clamp(
        Math.round(anchorIndex - boundedVisibleCount * ratio),
        0,
        Math.max(totalCount - boundedVisibleCount, 0),
      );
      const nextEndIndex = nextStartIndex + boundedVisibleCount;

      setVisibleCount(boundedVisibleCount);
      setAnchorEndIndex(nextEndIndex);
      setFollowingLatest(nextEndIndex >= totalCount);
      setHoveredIndex(null);
    },
    [mergedCandles.length, visibleCount, endIndex],
  );

  function handlePointerDown(event: React.PointerEvent<SVGSVGElement>) {
    dragStateRef.current = {
      startX: event.clientX,
      startEndIndex: endIndex,
    };
    event.currentTarget.setPointerCapture(event.pointerId);
  }

  function handlePointerMove(event: React.PointerEvent<SVGSVGElement>) {
    if (!chartData) return;

    if (dragStateRef.current) {
      const deltaX = event.clientX - dragStateRef.current.startX;
      moveViewport(dragStateRef.current.startEndIndex - Math.round(deltaX / chartData.slotWidth));
      return;
    }

    const x = event.clientX - event.currentTarget.getBoundingClientRect().left;
    setHoveredIndex(clamp(Math.floor(x / chartData.slotWidth), 0, visibleCandles.length - 1));
  }

  function handlePointerUp(event: React.PointerEvent<SVGSVGElement>) {
    if (event.currentTarget.hasPointerCapture(event.pointerId)) {
      event.currentTarget.releasePointerCapture(event.pointerId);
    }
    dragStateRef.current = null;
  }

  useEffect(() => {
    const onNativeWheel = (event: WheelEvent) => {
      const svg = svgRef.current;
      if (!svg || !chartData) return;
      if (!(event.target instanceof Node) || !svg.contains(event.target)) return;

      event.preventDefault();
      event.stopPropagation();

      const x = event.clientX - svg.getBoundingClientRect().left;
      const hoveredVisibleIndex = clamp(
        Math.floor(x / chartData.slotWidth),
        0,
        visibleCandles.length - 1,
      );
      const anchorGlobalIndex = visibleStartIndex + hoveredVisibleIndex;

      if (event.ctrlKey || event.metaKey) {
        const nextVisibleCount =
          event.deltaY < 0
            ? Math.max(MIN_VISIBLE_COUNT, visibleCount - ZOOM_STEP)
            : Math.min(mergedCandles.length, visibleCount + ZOOM_STEP);
        zoomTo(nextVisibleCount, anchorGlobalIndex);
        return;
      }

      const dominantDelta =
        Math.abs(event.deltaX) > Math.abs(event.deltaY) ? event.deltaX : event.deltaY;
      const movedCandles = Math.round(dominantDelta / Math.max(chartData.slotWidth * 0.8, 1));
      moveViewport(endIndex + movedCandles);
    };

    document.addEventListener("wheel", onNativeWheel, {
      passive: false,
      capture: true,
    });
    return () => {
      document.removeEventListener("wheel", onNativeWheel, {
        capture: true,
      });
    };
  }, [
    mergedCandles.length,
    chartData,
    endIndex,
    moveViewport,
    zoomTo,
    visibleCandles.length,
    visibleCount,
    visibleStartIndex,
  ]);

  const change = priceChange(coin.currentPrice, coin.changeRate, priceStepsOf(exchange, coin));
  const currentY =
    chartData && coin.currentPrice >= chartData.paddedMin && coin.currentPrice <= chartData.paddedMax
      ? chartData.getY(coin.currentPrice)
      : null;
  // 이름표에 반쯤 가려지는 가격은 적지 않는다.
  const priceLabels = (chartData?.yTicks ?? [])
    .map((price) => ({ price, y: chartData!.getY(price) }))
    .filter(({ y }) => currentY === null || Math.abs(y - currentY) >= TAG_CLEARANCE);

  return (
    <section
      aria-label="차트"
      className={cn(
        "panel flex flex-col pb-2.5",
        compact ? "pt-3.5 pl-4" : "pt-[18px] pl-6",
        className,
      )}
    >
      <div className={cn("flex flex-wrap items-center gap-x-3.5 gap-y-2.5", compact ? "pr-3.5" : "pr-[18px]")}>
        <div className="mr-auto flex min-w-0 items-center gap-x-3.5">
          <CoinIcon symbol={coin.symbol} size={compact ? 50 : 52} />
          <div className="min-w-0">
            {!compact && (
              <h1 className="text-sm font-bold">
                {coin.name}{" "}
                <span className="font-medium text-muted-foreground">
                  {coin.symbol}/{baseCurrency}
                </span>
              </h1>
            )}
            <p className={cn("flex flex-wrap items-center gap-y-0.5", compact ? "gap-x-2" : "mt-px gap-x-2.5")}>
              <span
                className={cn(
                  "font-display text-[34px] leading-[1.15] tracking-[-0.02em]",
                  compact && "w-full text-[33px]",
                )}
              >
                {coin.currentPrice > 0 ? formatPrice(coin.currentPrice, baseCurrency) : "-"}
              </span>
              {coin.currentPrice > 0 && (
                <>
                  <ChangeRateBadge
                    rate={coin.changeRate}
                    className={compact ? "px-2 text-[13.5px]" : "px-[11px] py-1 text-[15px]"}
                  />
                  {change !== 0 && (
                    <span className={cn("text-sm font-bold", change > 0 ? "text-positive" : "text-negative")}>
                      {formatPriceChange(change, baseCurrency)}
                    </span>
                  )}
                </>
              )}
            </p>
          </div>
        </div>
        <SegmentedControl
          label="차트 주기"
          items={INTERVAL_OPTIONS}
          value={interval}
          onChange={setInterval}
          size={compact ? "lg" : "xs"}
          fullWidth={compact}
          className={compact ? "w-full" : undefined}
          itemClassName={compact ? "px-0 text-[13.5px]" : undefined}
        />
      </div>

      {!compact && (
        <dl className="mt-3 mr-3 mb-2 flex min-h-[18px] flex-wrap gap-x-4 gap-y-0.5 text-[12.5px] font-semibold">
          {describedCandle && (
            <>
              {hoveredCandle && (
                <div>
                  <dt className="sr-only">시각</dt>
                  <dd className="font-medium text-subtle-foreground">
                    {formatCandleTime(hoveredCandle.time, interval)}
                  </dd>
                </div>
              )}
              {[
                ["시가", describedCandle.open],
                ["고가", describedCandle.high],
                ["저가", describedCandle.low],
                ["종가", describedCandle.close],
              ].map(([label, value]) => (
                <div key={label} className="flex gap-1">
                  <dt className="font-medium text-subtle-foreground">{label}</dt>
                  <dd>{formatPrice(Number(value), baseCurrency)}</dd>
                </div>
              ))}
            </>
          )}
        </dl>
      )}

      <div
        ref={chartRef}
        className={cn("relative min-h-0 flex-1 text-xs font-medium text-subtle-foreground", compact && "mt-2")}
      >
        {visibleCandles.length === 0 && (
          <p className="absolute inset-0 flex items-center justify-center pr-4 text-sm text-muted-foreground">
            {loading ? "차트를 불러오는 중입니다." : "차트 데이터가 없습니다."}
          </p>
        )}

        {chartData && (
          <>
            <svg
              ref={svgRef}
              role="img"
              aria-label={`${coin.name} 차트`}
              width={plotWidth}
              height={plotHeight}
              className="absolute top-0 left-0 touch-pan-y overflow-visible"
              onPointerDown={handlePointerDown}
              onPointerMove={handlePointerMove}
              onPointerUp={handlePointerUp}
              onPointerCancel={handlePointerUp}
              onPointerLeave={() => {
                dragStateRef.current = null;
                setHoveredIndex(null);
              }}
            >
              {/* 봉 사이 빈 곳에서도 끌고 확대할 수 있게 바탕을 깐다 */}
              <rect width={plotWidth} height={plotHeight} fill="transparent" />

              {chartData.yTicks.map((price) => (
                <line
                  key={price}
                  x1={0}
                  x2={plotWidth}
                  y1={chartData.getY(price)}
                  y2={chartData.getY(price)}
                  stroke="var(--divider)"
                  strokeWidth={1.5}
                  strokeDasharray="1 7"
                  strokeLinecap="round"
                />
              ))}

              {visibleCandles.map((candle, index) => {
                const x = chartData.getX(index);
                const openY = chartData.getY(candle.open);
                const closeY = chartData.getY(candle.close);
                const color = candle.close >= candle.open ? "var(--positive)" : "var(--negative)";

                return (
                  <g key={candle.time} stroke={color} fill={color}>
                    <line
                      x1={x}
                      x2={x}
                      y1={chartData.getY(candle.high)}
                      y2={chartData.getY(candle.low)}
                      strokeWidth={1.5}
                      strokeLinecap="round"
                    />
                    <rect
                      x={x - chartData.candleWidth / 2}
                      y={Math.min(openY, closeY)}
                      width={chartData.candleWidth}
                      height={Math.max(1.5, Math.abs(closeY - openY))}
                      strokeLinejoin="round"
                    />
                  </g>
                );
              })}

              {currentY !== null && (
                <line
                  x1={0}
                  x2={plotWidth}
                  y1={currentY}
                  y2={currentY}
                  stroke="var(--link)"
                  strokeWidth={1.5}
                  strokeDasharray="2 5"
                  strokeLinecap="round"
                />
              )}

              {hoveredIndex !== null && hoveredCandle && (
                <line
                  x1={chartData.getX(hoveredIndex)}
                  x2={chartData.getX(hoveredIndex)}
                  y1={0}
                  y2={plotHeight}
                  stroke="var(--foreground)"
                  strokeOpacity={0.3}
                  strokeWidth={1}
                  strokeDasharray="4 4"
                />
              )}
            </svg>

            <div aria-hidden="true" className="absolute top-0 right-0" style={{ width: AXIS_WIDTH }}>
              {priceLabels.map(({ price, y }) => (
                <span
                  key={price}
                  className="absolute left-2.5 -translate-y-1/2 whitespace-nowrap"
                  style={{ top: y }}
                >
                  {formatPrice(price, baseCurrency)}
                </span>
              ))}
              {currentY !== null && (
                <span
                  className="absolute left-[3px] -translate-y-1/2 rounded-[9px] bg-brand px-2 pt-[3px] pb-1 font-bold whitespace-nowrap text-brand-foreground"
                  style={{ top: currentY }}
                >
                  {formatPrice(coin.currentPrice, baseCurrency)}
                </span>
              )}
            </div>

            <div aria-hidden="true" className="absolute bottom-0 left-0 h-[18px]" style={{ width: plotWidth }}>
              {chartData.xTicks.map((tick) => (
                <span
                  key={tick.index}
                  className="absolute -translate-x-1/2 whitespace-nowrap"
                  style={{ left: chartData.getX(tick.index) }}
                >
                  {tick.label}
                </span>
              ))}
            </div>
          </>
        )}
      </div>
    </section>
  );
}
