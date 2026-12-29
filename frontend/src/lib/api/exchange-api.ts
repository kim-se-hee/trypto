import { apiGet } from "./client";

export interface ExchangeCoinResponse {
  exchangeCoinId: number;
  coinId: number;
  coinSymbol: string;
  coinName: string;
  price: number;
  changeRate: number;
  volume: number;
  /** 주문 가격 단위. 코인마다 단위가 다른 바이낸스만 값이 있다. */
  tickSize: number | null;
}

export function getExchangeCoins(exchangeId: number): Promise<ExchangeCoinResponse[]> {
  return apiGet<ExchangeCoinResponse[]>(`/api/exchanges/${exchangeId}/coins`);
}
