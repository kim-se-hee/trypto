/** 지갑의 코인 한 종류. 가지고 있지 않은 상장 코인도 수량 0 으로 들어간다. */
export interface WalletAsset {
  coinId: number;
  coinSymbol: string;
  coinName: string;
  available: number;
  /** 아직 체결되지 않은 주문에 묶인 수량 */
  locked: number;
  currentPrice: number;
}

export interface Wallet {
  walletId: number;
  baseCurrency: string;
  /** 기준 통화(KRW, USDT) 잔고. 코인이 아니라 목록에는 없다. */
  cash: { available: number; locked: number };
  assets: WalletAsset[];
}
