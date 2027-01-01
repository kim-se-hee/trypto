import type { ReactNode } from "react";
import { Link, useLocation } from "react-router-dom";
import { useAuth } from "@/contexts/AuthContext";
import { useLoginPrompt } from "@/contexts/LoginPromptContext";
import { cn } from "@/lib/utils";
import type { NavItem } from "./nav-items";

interface NavLinkItemProps {
  item: NavItem;
  className: string;
  children: (state: { locked: boolean }) => ReactNode;
}

/**
 * 메뉴 한 칸. 위 메뉴와 아래 메뉴가 잠금과 현재 위치 표시를 똑같이 쓴다.
 *
 * 잠긴 탭은 링크가 아니라 버튼으로 낸다. 링크로 보내면 보호 라우트가 /login 으로 튕겨
 * 보던 시세가 사라지지만, 버튼이면 화면은 그대로 두고 모달만 띄울 수 있다.
 */
export function NavLinkItem({ item, className, children }: NavLinkItemProps) {
  const { pathname } = useLocation();
  const { isAuthenticated } = useAuth();
  const { promptLogin } = useLoginPrompt();

  const isActive = pathname === item.path;
  const locked = item.requiresAuth === true && !isAuthenticated;
  const classes = cn(
    "pressable",
    isActive ? "bg-accent text-accent-foreground" : "text-muted-foreground",
    className,
  );

  if (locked) {
    return (
      <button type="button" onClick={promptLogin} className={classes}>
        {children({ locked })}
      </button>
    );
  }

  return (
    <Link to={item.path} aria-current={isActive ? "page" : undefined} className={classes}>
      {children({ locked })}
    </Link>
  );
}
