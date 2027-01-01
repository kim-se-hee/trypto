import { Lock } from "lucide-react";
import { Link, useLocation } from "react-router-dom";
import { Button } from "@/components/ui/button";
import { useAuth } from "@/contexts/AuthContext";
import { useLoginPrompt } from "@/contexts/LoginPromptContext";
import { cn } from "@/lib/utils";
import { Logo } from "./Logo";
import { NavLinkItem } from "./NavLinkItem";
import { ThemeToggle } from "./ThemeToggle";
import { UserAvatar } from "./UserAvatar";
import { NAV_ITEMS } from "./nav-items";

export function Header() {
  const { pathname } = useLocation();
  const { user, isAuthenticated } = useAuth();
  const { promptLogin } = useLoginPrompt();

  return (
    <header className="sticky top-0 z-40 border-b border-border bg-header backdrop-blur-md">
      <div className="flex h-15 items-center gap-[22px] px-4 md:h-16 md:px-[22px]">
        <Link to="/market" aria-label="trypto 홈" className="pressable">
          <Logo />
        </Link>

        {/* 좁은 화면에서는 같은 메뉴를 아래(BottomNav)에 둔다 */}
        <nav aria-label="주요 메뉴" className="hidden min-w-0 flex-1 gap-0.5 md:flex">
          {NAV_ITEMS.map((item) => (
            <NavLinkItem
              key={item.path}
              item={item}
              className="flex h-11 items-center gap-[5px] rounded-[14px] px-[15px] text-[15px] font-semibold whitespace-nowrap aria-[current=page]:font-bold"
            >
              {({ locked }) => (
                <>
                  {item.label}
                  {locked && <Lock className="size-3 opacity-75" strokeWidth={2.6} aria-hidden="true" />}
                </>
              )}
            </NavLinkItem>
          ))}
        </nav>

        <div className="ml-auto flex items-center gap-2 md:gap-3.5">
          <ThemeToggle />
          {isAuthenticated ? (
            <Link
              to="/mypage"
              aria-label="마이페이지"
              aria-current={pathname === "/mypage" ? "page" : undefined}
              className={cn(
                "pressable flex h-11 items-center gap-2 rounded-2xl text-sm font-bold md:pr-3.5 md:pl-1.5",
                pathname === "/mypage" && "md:bg-accent",
              )}
            >
              <UserAvatar />
              {user && <span className="hidden max-w-40 truncate md:inline">{user.nickname}</span>}
            </Link>
          ) : (
            <Button size="sm" onClick={promptLogin}>
              로그인
            </Button>
          )}
        </div>
      </div>
    </header>
  );
}
