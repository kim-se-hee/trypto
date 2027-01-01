import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { cn } from "@/lib/utils";
import { formatChangeRate, formatPrice, getCurrencySymbol } from "@/lib/formatters";
import {
  candleTzOffsetMinutes,
  findCandles,
  normalizeCandleTime,
  resolveCandleExchangeCode,
  type CandleInterval,
  type CandleItem,
} from "@/lib/api/candle-api";
import { connect, isConnected, subscribeTickers } from "@/lib/api/websocket";
import { useIsMobile } from "@/hooks/useMediaQuery";
import type { CoinData } from "@/lib/types/coins";

interface CandleChartPanelProps {
  exchangeKey: string;
  exchangeId: number;
  baseCurrency: string;
  coin: CoinData;
}

// 아직 못 받아온 구간에서는 늘 같은 빈 배열을 돌려준다. 매번 새 배열을 만들면 이 값을 지켜보는
// 합성 결과가 헛되이 다시 계산된다.
const EMPTY_CANDLES: CandleItem[] = [];

const INTERVAL_OPTIONS: { value: CandleInterval; label: string; candleCount: number }[] = [
  { value: "1m", label: "1분", candleCount: 120 },
  { value: "1h", label: "1시간", candleCount: 96 },
  { value: "4h", label: "4시간", candleCount: 84 },
  { value: "1d", label: "일", candleCount: 90 },
  { value: "1w", label: "주", candleCount: 72 },
  { value: "1M", label: "월", candleCount: 48 },
];

const DEFAULT_VISIBLE_COUNT: Record<CandleInterval, number> = {
  "1m": 40,
  "1h": 32,
  "4h": 28,
  "1d": 32,
  "1w": 24,
  "1M": 18,
};

function defaultVisibleCount(interval: CandleInterval, isMobile: boolean): number {
  return isMobile ? MOBILE_VISIBLE_COUNT[interval] : DEFAULT_VISIBLE_COUNT[interval];
}

const MIN_VISIBLE_COUNT = 12;
// 보이는 구간의 왼쪽 끝이 이 개수만큼 남았을 때 미리 과거 캔들을 당겨 온다. 벽에 닿기 전에
// 채워 두어야 스와이프가 끊기지 않는다.
const PREFETCH_THRESHOLD = 8;
// 봉이 닫혀도 서버 캔들은 InfluxDB 집계 주기(1분 + 오프셋 10초)만큼 늦게 나온다. 그동안은 실시간
// 시세로 만든 봉이 자리를 지켜야 하므로, 서버가 따라잡을 때까지 몇 개는 들고 있는다.
const LIVE_CANDLE_LIMIT = 4;
const RECONCILE_DELAY_MS = 15_000;

// SVG 는 viewBox 를 화면 폭에 맞춰 통째로 줄인다. 데스크톱 비율(960×440)을 좁은 화면에 그대로 쓰면
// 높이가 납작해지고 글자도 같은 비율로 줄어 읽을 수 없다. 좁은 화면은 세로로 긴 좌표계를 따로 쓴다.
const DESKTOP_CHART = {
  width: 960,
  height: 440,
  padding: { top: 20, right: 124, bottom: 42, left: 20 },
  axisFontSize: 13,
  tickFontSize: 12,
} as const;

const MOBILE_CHART = {
  width: 380,
  height: 340,
  padding: { top: 14, right: 70, bottom: 30, left: 10 },
  axisFontSize: 9,
  tickFontSize: 9,
} as const;

// 좁은 화면은 봉을 적게 띄워야 한 봉이 손끝으로 짚을 만큼 넓어진다.
const MOBILE_VISIBLE_COUNT: Record<CandleInterval, number> = {
  "1m": 24,
  "1h": 20,
  "4h": 18,
  "1d": 20,
  "1w": 16,
  "1M": 12,
};

const TOOLTIP_WIDTH = 220;
const TOOLTIP_HEIGHT = 138;
const TOOLTIP_OFFSET_X = 10;
const TOOLTIP_OFFSET_Y = 10;

function clamp(value: number, min: number, max: number): number {
  return Math.min(Math.max(value, min), max);
}

function formatAxisLabel(value: number, baseCurrency: string): string {
  return `${getCurrencySymbol(baseCurrency)}${formatPrice(value, baseCurrency)}`;
}

function formatTooltipTime(time: string): string {
  const date = new Date(time);
  if (Number.isNaN(date.getTime())) return "-";
  return new Intl.DateTimeFormat("ko-KR", {
    year: "2-digit",
    month: "numeric",
    day: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
  }).format(date);
}

function formatTickTime(time: string, interval: CandleInterval): string {
  const date = new Date(time);
  if (Number.isNaN(date.getTime())) return "";

  if (interval === "1m") {
    return new Intl.DateTimeFormat("ko-KR", {
      hour: "2-digit",
      minute: "2-digit",
    }).format(date);
  }

  if (interval === "1h" || interval === "4h") {
    return new Intl.DateTimeFormat("ko-KR", {
      month: "numeric",
      day: "numeric",
      hour: "2-digit",
    }).format(date);
  }

  if (interval === "1M") {
    return new Intl.DateTimeFormat("ko-KR", {
      year: "2-digit",
      month: "numeric",
    }).format(date);
  }

  return new Intl.DateTimeFormat("ko-KR", {
    month: "numeric",
    day: "numeric",
  }).format(date);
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

export function CandleChartPanel({
  exchangeKey,
  exchangeId,
  baseCurrency,
  coin,
}: CandleChartPanelProps) {
  const chartContainerRef = useRef<HTMLDivElement | null>(null);
  const isMobile = useIsMobile();
  // 두 상수 중 하나를 가리키므로 참조가 그대로다. 아래 합성 결과들이 매 렌더 다시 계산되지 않는다.
  const metrics = isMobile ? MOBILE_CHART : DESKTOP_CHART;
  const [interval, setInterval] = useState<CandleInterval>("1d");
  // 어느 요청의 결과인지 함께 담아 둔다. 그래야 코인·거래소·주기를 막 바꾼 직후의 '아직 못 받은 상태'를
  // 이펙트에서 비우지 않고 렌더에서 그대로 판단할 수 있다.
  const [loaded, setLoaded] = useState<{ key: string; candles: CandleItem[] } | null>(null);
  const [live, setLive] = useState<{ key: string; candles: CandleItem[] } | null>(null);
  const [visibleCount, setVisibleCount] = useState(() => defaultVisibleCount("1d", isMobile));
  const [anchorEndIndex, setAnchorEndIndex] = useState(0);
  const [followingLatest, setFollowingLatest] = useState(true);
  const [hoveredIndex, setHoveredIndex] = useState<number | null>(null);
  const [pointerPosition, setPointerPosition] = useState<{ x: number; y: number } | null>(null);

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

    const option = INTERVAL_OPTIONS.find((item) => item.value === interval);

    try {
      return await findCandles({
        exchange: exchangeCode,
        coin: coin.symbol,
        interval,
        limit: option?.candleCount ?? 60,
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
      setVisibleCount(defaultVisibleCount(interval, isMobile));
      setAnchorEndIndex(candles.length);
      setFollowingLatest(true);
      setHoveredIndex(null);
      setPointerPosition(null);
      // 코인·거래소·주기가 바뀌면 과거 페이징 상태를 처음으로 되돌린다.
      hasMorePastRef.current = true;
      loadingPastRef.current = false;
    });

    return () => {
      cancelled = true;
    };
  }, [fetchCandles, interval, isMobile, requestKey]);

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
    if (visibleCandles.length === 0) return null;

    const minPrice = Math.min(...visibleCandles.map((candle) => candle.low));
    const maxPrice = Math.max(...visibleCandles.map((candle) => candle.high));
    const range = maxPrice - minPrice || maxPrice * 0.02 || 1;
    const paddedMin = Math.max(0, minPrice - range * 0.08);
    const paddedMax = maxPrice + range * 0.08;
    const plotWidth = metrics.width - metrics.padding.left - metrics.padding.right;
    const plotHeight = metrics.height - metrics.padding.top - metrics.padding.bottom;
    const slotWidth = plotWidth / visibleCandles.length;
    const candleWidth = Math.max(4, Math.min(16, slotWidth * 0.62));

    const getX = (index: number) => metrics.padding.left + (index + 0.5) * slotWidth;
    const getY = (price: number) =>
      metrics.padding.top + (1 - (price - paddedMin) / (paddedMax - paddedMin || 1)) * plotHeight;

    const yTicks = Array.from({ length: 4 }, (_, index) => {
      const value = paddedMax - ((paddedMax - paddedMin) / 3) * index;
      return { value, y: getY(value) };
    });

    const xTickStep = Math.max(1, Math.floor(visibleCandles.length / (isMobile ? 3 : 4)));
    const lastIndex = visibleCandles.length - 1;
    const xTicks = visibleCandles
      .map((candle, index) => ({
        index,
        x: getX(index),
        label: formatTickTime(candle.time, interval),
      }))
      .filter((tick) => {
        if (tick.index % xTickStep === 0) return true;
        // 마지막 봉의 시각은 따로 세운다. 다만 바로 앞 눈금과 붙으면 글자가 겹치므로 그때는 세우지 않는다.
        return tick.index === lastIndex && lastIndex % xTickStep >= xTickStep / 2;
      });

    const first = visibleCandles[0];
    const last = visibleCandles[visibleCandles.length - 1];
    const changeRate =
      first.close === 0 ? 0 : ((last.close - first.close) / first.close) * 100;

    const hoverPoints = visibleCandles.map((candle, index) => ({
      ...candle,
      x: getX(index),
      highY: getY(candle.high),
      lowY: getY(candle.low),
      openY: getY(candle.open),
      closeY: getY(candle.close),
      chartIndex: index,
    }));

    return {
      plotWidth,
      slotWidth,
      candleWidth,
      getX,
      getY,
      yTicks,
      xTicks,
      hoverPoints,
      latest: last,
      changeRate,
    };
  }, [interval, isMobile, metrics, visibleCandles]);

  const hoveredCandle =
    chartData && hoveredIndex !== null ? chartData.hoverPoints[hoveredIndex] : null;

  // pointerPosition 은 포인터가 움직일 때 이미 커서 옆으로 밀고 컨테이너 안으로 가둔 좌표다.
  const tooltipLeft = pointerPosition?.x ?? 12;
  const tooltipTop = pointerPosition?.y ?? 8;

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
    const option = INTERVAL_OPTIONS.find((item) => item.value === interval);

    try {
      const older = await findCandles({
        exchange: exchangeCode,
        coin: coin.symbol,
        interval,
        limit: option?.candleCount ?? 60,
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

    const svgRect = event.currentTarget.getBoundingClientRect();
    const containerRect = chartContainerRef.current?.getBoundingClientRect() ?? svgRect;
    const x = ((event.clientX - svgRect.left) / svgRect.width) * metrics.width;
    const y = ((event.clientY - svgRect.top) / svgRect.height) * metrics.height;
    const localX = event.clientX - containerRect.left;
    const localY = event.clientY - containerRect.top;

    if (dragStateRef.current) {
      const deltaX = event.clientX - dragStateRef.current.startX;
      const movedCandles = Math.round(deltaX / Math.max(chartData.slotWidth, 1));
      moveViewport(dragStateRef.current.startEndIndex - movedCandles);
      return;
    }

    const isOutsidePlot =
      x < metrics.padding.left ||
      x > metrics.width - metrics.padding.right ||
      y < metrics.padding.top ||
      y > metrics.height - metrics.padding.bottom;
    if (isOutsidePlot) {
      setHoveredIndex(null);
      setPointerPosition(null);
      return;
    }

    let nextHoveredIndex: number | null = null;

    chartData.hoverPoints.forEach((candle, index) => {
      const horizontalDistance = Math.abs(candle.x - x);
      if (horizontalDistance > chartData.candleWidth) {
        return;
      }

      const upperY = Math.min(candle.highY, candle.lowY) - 10;
      const lowerY = Math.max(candle.highY, candle.lowY) + 10;
      if (y < upperY || y > lowerY) {
        return;
      }

      nextHoveredIndex = index;
    });

    setHoveredIndex(nextHoveredIndex);
    if (nextHoveredIndex === null) {
      setPointerPosition(null);
      return;
    }

    const containerWidth = containerRect.width;
    const containerHeight = containerRect.height;
    const nextLeft =
      localX + TOOLTIP_OFFSET_X + TOOLTIP_WIDTH > containerWidth - 8
        ? localX - TOOLTIP_WIDTH - TOOLTIP_OFFSET_X
        : localX + TOOLTIP_OFFSET_X;
    const nextTop =
      localY + TOOLTIP_OFFSET_Y + TOOLTIP_HEIGHT > containerHeight - 8
        ? localY - TOOLTIP_HEIGHT - TOOLTIP_OFFSET_Y
        : localY + TOOLTIP_OFFSET_Y;

    setPointerPosition({
      x: clamp(nextLeft, 8, containerWidth - TOOLTIP_WIDTH - 8),
      y: clamp(nextTop, 8, containerHeight - TOOLTIP_HEIGHT - 8),
    });
  }

  function handlePointerUp(event: React.PointerEvent<SVGSVGElement>) {
    if (event.currentTarget.hasPointerCapture(event.pointerId)) {
      event.currentTarget.releasePointerCapture(event.pointerId);
    }
    dragStateRef.current = null;
  }

  useEffect(() => {
    const onNativeWheel = (event: WheelEvent) => {
      const container = chartContainerRef.current;
      if (!container || !chartData) return;

      const target = event.target;
      if (!(target instanceof Node) || !container.contains(target)) return;

      event.preventDefault();
      event.stopPropagation();

      const rect = container.getBoundingClientRect();
      const x = ((event.clientX - rect.left) / rect.width) * metrics.width;
      const hoveredVisibleIndex = clamp(
        Math.floor((x - metrics.padding.left) / Math.max(chartData.slotWidth, 1)),
        0,
        Math.max(visibleCandles.length - 1, 0),
      );
      const anchorGlobalIndex = visibleStartIndex + hoveredVisibleIndex;

      if (event.ctrlKey || event.metaKey) {
        const nextVisibleCount =
          event.deltaY < 0
            ? Math.max(MIN_VISIBLE_COUNT, visibleCount - 4)
            : Math.min(mergedCandles.length, visibleCount + 4);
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
    metrics,
    moveViewport,
    zoomTo,
    visibleCandles.length,
    visibleCount,
    visibleStartIndex,
  ]);

  return (
    <section className="overflow-hidden rounded-xl border border-border bg-card">
      <div className="border-b border-border/50 px-4 py-4 sm:px-6 sm:py-5">
        <div className="flex flex-col gap-3 xl:flex-row xl:items-end xl:justify-between">
          <div className="space-y-1.5 sm:space-y-2">
            <div className="flex flex-wrap items-end gap-x-2 gap-y-1">
              <h2 className="text-2xl font-bold tracking-tight sm:text-4xl">
                {coin.symbol}
                <span className="ml-2 text-lg font-semibold text-muted-foreground sm:text-2xl">
                  / {baseCurrency}
                </span>
              </h2>
              <span className="pb-0.5 text-sm font-medium text-muted-foreground sm:pb-1 sm:text-base">
                {coin.name}
              </span>
            </div>

            <div className="flex flex-wrap items-center gap-2 sm:gap-3">
              <p className="font-mono text-2xl font-bold tabular-nums sm:text-4xl">
                {getCurrencySymbol(baseCurrency)}
                {formatPrice(coin.currentPrice, baseCurrency)}
              </p>
              <span
                className={cn(
                  "rounded-full px-2.5 py-1 text-xs font-bold sm:px-3 sm:py-1.5 sm:text-sm",
                  coin.changeRate > 0 && "bg-positive/15 text-positive",
                  coin.changeRate < 0 && "bg-negative/15 text-negative",
                  coin.changeRate === 0 && "bg-secondary text-muted-foreground",
                )}
              >
                {formatChangeRate(coin.changeRate)}
              </span>
            </div>
          </div>

          <div className="flex min-w-0 flex-col gap-2 xl:items-end">
            <div className="no-scrollbar -mx-4 overflow-x-auto px-4 sm:mx-0 sm:px-0">
              <div className="flex min-w-max flex-nowrap gap-1.5 pb-1 sm:gap-2">
              {INTERVAL_OPTIONS.map((option) => (
                <button
                  key={option.value}
                  onClick={() => setInterval(option.value)}
                  className={cn(
                    "rounded-full border px-3 py-1.5 text-xs font-semibold transition-all sm:px-4 sm:py-2 sm:text-sm",
                    interval === option.value
                      ? "border-primary bg-primary text-primary-foreground"
                      : "border-border/70 bg-card text-muted-foreground hover:border-primary/30 hover:text-foreground",
                  )}
                >
                  {option.label}
                </button>
              ))}
              </div>
            </div>
          </div>
        </div>
      </div>

      <div className="px-3 py-3 sm:px-6 sm:py-6">
        {!chartData ? (
          <div className="flex h-56 items-center justify-center rounded-[24px] border border-border/60 bg-card text-center text-sm text-muted-foreground sm:h-64">
            {loading ? "캔들 데이터를 불러오는 중..." : "캔들 데이터가 부족합니다"}
          </div>
        ) : (
        <div
          ref={chartContainerRef}
          className="relative overflow-hidden rounded-[24px] border border-border/60 bg-card"
          style={{ overscrollBehavior: "contain" }}
        >
          <svg
            viewBox={`0 0 ${metrics.width} ${metrics.height}`}
            className="block w-full touch-none"
            style={{ touchAction: "none" }}
            onPointerDown={handlePointerDown}
            onPointerMove={handlePointerMove}
            onPointerUp={handlePointerUp}
            onPointerLeave={() => {
              dragStateRef.current = null;
              setHoveredIndex(null);
              setPointerPosition(null);
            }}
          >
            {chartData.yTicks.map((tick) => (
              <g key={tick.value}>
                <line
                  x1={metrics.padding.left}
                  y1={tick.y}
                  x2={metrics.width - metrics.padding.right}
                  y2={tick.y}
                  stroke="var(--border)"
                  strokeWidth={1}
                  strokeDasharray="4 6"
                />
                <text
                  x={metrics.width - 6}
                  y={tick.y + 4}
                  textAnchor="end"
                  fill="var(--muted-foreground)"
                  fontSize={metrics.axisFontSize}
                >
                  {formatAxisLabel(tick.value, baseCurrency)}
                </text>
              </g>
            ))}

            {chartData.xTicks.map((tick) => (
              <text
                key={`${tick.index}-${tick.label}`}
                x={tick.x}
                y={metrics.height - 10}
                textAnchor="middle"
                fill="var(--muted-foreground)"
                fontSize={metrics.tickFontSize}
              >
                {tick.label}
              </text>
            ))}

            {visibleCandles.map((candle, index) => {
              const x = chartData.getX(index);
              const openY = chartData.getY(candle.open);
              const closeY = chartData.getY(candle.close);
              const highY = chartData.getY(candle.high);
              const lowY = chartData.getY(candle.low);
              const bodyTop = Math.min(openY, closeY);
              const bodyHeight = Math.max(2, Math.abs(closeY - openY));
              const isUp = candle.close >= candle.open;

              return (
                <g key={`${candle.time}-${index}`}>
                  <line
                    x1={x}
                    y1={highY}
                    x2={x}
                    y2={lowY}
                    stroke={isUp ? "var(--positive)" : "var(--negative)"}
                    strokeWidth={1.6}
                    strokeLinecap="round"
                  />
                  <rect
                    x={x - chartData.candleWidth / 2}
                    y={bodyTop}
                    width={chartData.candleWidth}
                    height={bodyHeight}
                    rx={2}
                    fill={isUp ? "var(--positive)" : "var(--negative)"}
                    opacity={hoveredIndex === index ? 1 : 0.9}
                  />
                </g>
              );
            })}

            {hoveredCandle && (
              <>
                <line
                  x1={hoveredCandle.x}
                  y1={metrics.padding.top}
                  x2={hoveredCandle.x}
                  y2={metrics.height - metrics.padding.bottom}
                  stroke="var(--foreground)"
                  strokeOpacity="0.24"
                  strokeWidth={1}
                  strokeDasharray="4 4"
                />
                <line
                  x1={metrics.padding.left}
                  y1={chartData.getY(hoveredCandle.close)}
                  x2={metrics.width - metrics.padding.right}
                  y2={chartData.getY(hoveredCandle.close)}
                  stroke="var(--foreground)"
                  strokeOpacity="0.16"
                  strokeWidth={1}
                  strokeDasharray="4 4"
                />
              </>
            )}
          </svg>

          {hoveredCandle && (
            <div
              className="pointer-events-none absolute z-10 w-[220px] rounded-xl border border-popover-border bg-popover px-3 py-2.5 text-sm text-popover-foreground shadow-dialog"
              style={{
                left: `${tooltipLeft}px`,
                top: `${tooltipTop}px`,
              }}
            >
              <p className="font-semibold">{formatTooltipTime(hoveredCandle.time)}</p>
              <div className="mt-2 space-y-0.5 font-mono">
                <div className="grid grid-cols-[44px_minmax(0,1fr)] items-center gap-2">
                  <span className="text-muted-foreground">시가</span>
                  <span className="text-right">{formatAxisLabel(hoveredCandle.open, baseCurrency)}</span>
                </div>
                <div className="grid grid-cols-[44px_minmax(0,1fr)] items-center gap-2">
                  <span className="text-muted-foreground">고가</span>
                  <span className="text-right">{formatAxisLabel(hoveredCandle.high, baseCurrency)}</span>
                </div>
                <div className="grid grid-cols-[44px_minmax(0,1fr)] items-center gap-2">
                  <span className="text-muted-foreground">저가</span>
                  <span className="text-right">{formatAxisLabel(hoveredCandle.low, baseCurrency)}</span>
                </div>
                <div className="grid grid-cols-[44px_minmax(0,1fr)] items-center gap-2">
                  <span className="text-muted-foreground">종가</span>
                  <span className="text-right">{formatAxisLabel(hoveredCandle.close, baseCurrency)}</span>
                </div>
              </div>
            </div>
          )}
        </div>
        )}
      </div>
    </section>
  );
}
