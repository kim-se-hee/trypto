import { BITHUMB_PRICE_STEPS, UPBIT_PRICE_STEPS, type PriceStep } from "@/lib/price-step";

export interface CoinData {
  symbol: string;
  name: string;
  currentPrice: number;
  changeRate: number;
  volume: number;
  /** 이 코인의 주문 가격 단위. 없으면 거래소의 가격 단위 표(`priceSteps`)를 쓴다. */
  tickSize: number | null;
  /** 이 시세를 만든 체결의 거래소 시각(ms). 실시간 시세로 갱신된 코인에만 있다. */
  tickedAt?: number;
}

const COIN_COLORS: Record<string, string> = {
  BTC: "#f7931a",
  ETH: "#627eea",
  XRP: "#00aae4",
  SOL: "#9945ff",
  DOGE: "#c2a633",
  ADA: "#0033ad",
  AVAX: "#e84142",
  DOT: "#e6007a",
  LINK: "#2a5ada",
  MATIC: "#8247e5",
  ATOM: "#2e3148",
  UNI: "#ff007a",
  AAVE: "#b6509e",
  SAND: "#04adef",
  MANA: "#ff2d55",
  BNB: "#f3ba2f",
  ARB: "#28a0f0",
  OP: "#ff0420",
  EOS: "#000000",
  TRX: "#ef0027",
  QTUM: "#2e9ad0",
  JUP: "#00d18c",
  BONK: "#f8a100",
  RAY: "#6c5ce7",
  ORCA: "#ffda44",
  MNGO: "#e4572e",
  PYTH: "#7b61ff",
  WIF: "#c08b5c",
  RENDER: "#1a1a2e",
  HNT: "#474dff",
  MSOL: "#9945ff",
};

export function getCoinColor(symbol: string): string {
  return COIN_COLORS[symbol] ?? "#8b949e";
}

// feeRate 는 서버 application.yml 의 거래소별 fee-rate 와 같은 값이어야 한다.
// 다르면 매수 100% 버튼이 수수료 몫을 잘못 비워 주문이 잔고 부족으로 거절된다.
// minOrderAmount 는 서버 OrderAmountPolicy 의 최소 주문 금액이다.
// 바이낸스의 가격 단위는 코인마다 달라 표로 둘 수 없다. 코인 목록의 tickSize 를 쓴다.
export const EXCHANGES = [
  { id: 1, key: "upbit", name: "업비트", type: "CEX" as const, baseCurrency: "KRW", feeRate: 0.0005, minOrderAmount: 5000, priceSteps: UPBIT_PRICE_STEPS },
  { id: 2, key: "bithumb", name: "빗썸", type: "CEX" as const, baseCurrency: "KRW", feeRate: 0.0025, minOrderAmount: 5000, priceSteps: BITHUMB_PRICE_STEPS },
  { id: 3, key: "binance", name: "바이낸스", type: "CEX" as const, baseCurrency: "USDT", feeRate: 0.001, minOrderAmount: 5, priceSteps: [] },
];

export type Exchange = (typeof EXCHANGES)[number];

/** 이 코인의 주문 가격이 움직이는 단위. 코인마다 다른 거래소(바이낸스)는 코인이 들고 있는 값을 쓴다. */
export function priceStepsOf(exchange: Exchange, coin: CoinData): PriceStep[] {
  return coin.tickSize ? [{ from: 0, step: coin.tickSize }] : exchange.priceSteps;
}
