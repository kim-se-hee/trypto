import { ThemeToggle } from "@/components/layout/ThemeToggle";
import { Button } from "@/components/ui/button";
import { useAuth } from "@/contexts/AuthContext";
import { useLoginPrompt } from "@/contexts/LoginPromptContext";
import type { CoinData } from "@/lib/types/coins";

interface CoinDetailHeaderProps {
  coin: CoinData;
  baseCurrency: string;
  onBack: () => void;
}

/** 좁은 화면의 코인 상세 머리말. 메뉴 대신 뒤로 가기와 코인 이름이 들어간다. */
export function CoinDetailHeader({ coin, baseCurrency, onBack }: CoinDetailHeaderProps) {
  const { isAuthenticated, isAuthLoading } = useAuth();
  const { promptLogin } = useLoginPrompt();

  return (
    <header className="flex h-14 shrink-0 items-center gap-2 pr-3.5 pl-1.5">
      <button
        type="button"
        aria-label="코인 목록으로"
        onClick={onBack}
        className="pressable -mr-2 flex size-11 shrink-0 items-center justify-center text-link"
      >
        <svg
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          strokeWidth="3"
          strokeLinecap="round"
          strokeLinejoin="round"
          aria-hidden="true"
          className="size-6"
        >
          <path d="M15 5l-7 7 7 7" />
        </svg>
      </button>
      <h1 className="min-w-0 flex-1 truncate text-base font-bold">
        {coin.name}{" "}
        <span className="font-medium text-muted-foreground">
          {coin.symbol}/{baseCurrency}
        </span>
      </h1>
      <ThemeToggle />
      {!isAuthenticated && !isAuthLoading && (
        <Button size="sm" onClick={promptLogin}>
          로그인
        </Button>
      )}
    </header>
  );
}
