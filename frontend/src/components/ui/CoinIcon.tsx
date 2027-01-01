import type { ReactNode } from "react";
import { coinTone, type CoinTone } from "@/lib/coin-tone";
import { cn } from "@/lib/utils";

const TONES: Record<CoinTone, string> = {
  violet: "bg-brand text-brand-foreground [--edge:var(--brand-edge)]",
  yellow: "bg-highlight text-highlight-foreground [--edge:var(--highlight-edge)]",
  teal: "bg-primary text-primary-foreground [--edge:var(--primary-edge)]",
  blue: "bg-coin-blue text-coin-blue-foreground [--edge:var(--coin-blue-edge)]",
  pink: "bg-coin-pink text-coin-pink-foreground [--edge:var(--coin-pink-edge)]",
};

const GLYPHS: Record<string, ReactNode> = {
  BTC: (
    <path
      transform="rotate(12 12 12)"
      d="M8.6 5.6h4.2a3 3 0 0 1 0 6H8.6zM8.6 11.6h4.9a3.2 3.2 0 0 1 0 6.4H8.6zM10.4 3.4v2.2M13 3.4v2.2M10.4 18v2.4M13 18v2.4M6.8 5.6h2M6.8 18h2"
      fill="none"
      stroke="currentColor"
      strokeWidth="2"
      strokeLinejoin="round"
      strokeLinecap="round"
    />
  ),
  ETH: (
    <>
      <path d="M12 2.8 17.6 12 12 15.2 6.4 12z" fill="currentColor" />
      <path d="M12 17.2 17.4 14 12 21.4 6.6 14z" fill="currentColor" opacity=".8" />
    </>
  ),
  XRP: (
    <path
      d="M6 5.5l3.4 3.3a3.8 3.8 0 0 0 5.2 0L18 5.5M6 18.5l3.4-3.3a3.8 3.8 0 0 1 5.2 0L18 18.5"
      fill="none"
      stroke="currentColor"
      strokeWidth="2.6"
      strokeLinecap="round"
    />
  ),
  SOL: (
    <path d="M8.4 7.6h10M5.6 12h10M8.4 16.4h10" stroke="currentColor" strokeWidth="2.8" strokeLinecap="round" />
  ),
};

interface CoinIconProps {
  symbol: string;
  /** 지름(px) */
  size?: number;
  /** 코인의 색 대신 쓸 색. 옆에 놓인 조각과 색을 맞출 때 준다. */
  tone?: CoinTone;
  className?: string;
}

/** 코인 앞에 붙는 동그란 표시. 널리 알려진 코인은 기호로, 나머지는 첫 글자로 그린다. */
export function CoinIcon({ symbol, size = 30, tone = coinTone(symbol), className }: CoinIconProps) {
  const glyph = GLYPHS[symbol];

  return (
    <span
      aria-hidden="true"
      className={cn(
        "inline-flex shrink-0 items-center justify-center rounded-full",
        TONES[tone],
        className,
      )}
      style={{ width: size, height: size, boxShadow: `inset 0 0 0 ${size * 0.07}px var(--edge)` }}
    >
      {glyph ? (
        <svg viewBox="0 0 24 24" width={size * 0.62} height={size * 0.62}>
          {glyph}
        </svg>
      ) : (
        <span className="font-display leading-none" style={{ fontSize: size * 0.43 }}>
          {symbol.charAt(0)}
        </span>
      )}
    </span>
  );
}
