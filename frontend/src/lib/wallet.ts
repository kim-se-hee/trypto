import { SMALL_AMOUNT_THRESHOLD } from "@/lib/formatters";
import { roundQuantity } from "@/lib/order-format";
import type { Wallet, WalletAsset } from "@/lib/types/wallet";

export interface ValuedAsset extends WalletAsset {
  /** 사용 가능과 잠금을 더한 보유수량 */
  quantity: number;
  /** 지금 시세로 셈한 평가금액 */
  value: number;
}

/** 평가금액이 큰 것부터 늘어놓는다. 시세를 모르는 코인도 가지고 있으면 없는 코인보다 위에 둔다. */
export function valuateAssets(assets: WalletAsset[]): ValuedAsset[] {
  return assets
    .map((asset) => {
      const quantity = roundQuantity(asset.available + asset.locked);
      return { ...asset, quantity, value: quantity * asset.currentPrice };
    })
    .sort((a, b) => b.value - a.value || Number(b.quantity > 0) - Number(a.quantity > 0));
}

/** 기준 통화 잔고와 모든 코인의 평가금액을 더한 값 */
export function totalAssetOf({ cash, assets }: Wallet): number {
  return assets.reduce(
    (sum, asset) => sum + (asset.available + asset.locked) * asset.currentPrice,
    cash.available + cash.locked,
  );
}

/** 소액 제외를 켰을 때 숨길 자산인지. 가지고 있지 않은 코인도 숨는다. */
export function isSmallAsset(asset: ValuedAsset, baseCurrency: string): boolean {
  return asset.value < (SMALL_AMOUNT_THRESHOLD[baseCurrency] ?? 1);
}
