import type { Holding, Portfolio } from "@/lib/types/portfolio";

interface Valuation {
  buyAmount: number;
  evalAmount: number;
  profitLoss: number;
  /** 수익률. 1 이 100% 다. */
  profitRate: number;
}

export type ValuedHolding = Holding & Valuation;

export interface PortfolioSummary extends Valuation {
  totalAsset: number;
}

function valuate(buyAmount: number, evalAmount: number): Valuation {
  const profitLoss = evalAmount - buyAmount;
  return { buyAmount, evalAmount, profitLoss, profitRate: buyAmount > 0 ? profitLoss / buyAmount : 0 };
}

export function valuateHolding(holding: Holding): ValuedHolding {
  return {
    ...holding,
    ...valuate(holding.avgBuyPrice * holding.quantity, holding.currentPrice * holding.quantity),
  };
}

export function summarize({ cash, holdings }: Portfolio): PortfolioSummary {
  const valued = holdings.map(valuateHolding);
  const total = valuate(
    valued.reduce((sum, h) => sum + h.buyAmount, 0),
    valued.reduce((sum, h) => sum + h.evalAmount, 0),
  );
  return { ...total, totalAsset: cash + total.evalAmount };
}
