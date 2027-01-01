export interface Holding {
  coinSymbol: string;
  coinName: string;
  quantity: number;
  avgBuyPrice: number;
  currentPrice: number;
}

export interface Portfolio {
  baseCurrency: string;
  /** 기축통화 총 잔고. 미체결 주문에 묶인 금액도 들어 있다. */
  cash: number;
  holdings: Holding[];
}
