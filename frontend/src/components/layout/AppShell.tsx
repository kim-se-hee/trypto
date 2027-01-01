import type { ReactNode } from "react";
import { cn } from "@/lib/utils";
import { BottomNav } from "./BottomNav";
import { Header } from "./Header";

interface AppShellProps {
  children: ReactNode;
  /** 메뉴에서 한 단계 더 들어간 화면. 좁은 화면에서는 위아래 메뉴 대신 그 화면이 제 머리말과 버튼을 깐다. */
  isDetail?: boolean;
}

/** 메뉴가 있는 모든 화면의 틀. 바탕, 위 메뉴, 좁은 화면의 아래 메뉴를 함께 깐다. */
export function AppShell({ children, isDetail = false }: AppShellProps) {
  return (
    <div
      className={cn(
        "min-h-dvh bg-background bg-page md:pb-0",
        // 아래 메뉴가 떠 있는 만큼 비워 두지 않으면 마지막 내용이 메뉴에 가린다.
        !isDetail && "pb-[calc(5rem+env(safe-area-inset-bottom))]",
      )}
    >
      {/* 감싼 상자가 높이를 가지면 머리말이 위에 붙어 있지 못하므로 contents 로 둔다 */}
      <div className={cn("contents", isDetail && "max-md:hidden")}>
        <Header />
      </div>
      {children}
      {!isDetail && <BottomNav />}
    </div>
  );
}
