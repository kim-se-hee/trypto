import type { ReactNode } from "react";
import { BottomNav } from "./BottomNav";
import { Header } from "./Header";

interface AppShellProps {
  children: ReactNode;
}

/** 메뉴가 있는 모든 화면의 틀. 바탕, 위 메뉴, 좁은 화면의 아래 메뉴를 함께 깐다. */
export function AppShell({ children }: AppShellProps) {
  return (
    // 아래 메뉴가 떠 있는 만큼 비워 두지 않으면 마지막 내용이 메뉴에 가린다.
    <div className="min-h-dvh bg-background bg-page pb-[calc(5rem+env(safe-area-inset-bottom))] md:pb-0">
      <Header />
      {children}
      <BottomNav />
    </div>
  );
}
