import { Link } from "react-router-dom";
import { Logo } from "@/components/layout/Logo";
import { ThemeToggle } from "@/components/layout/ThemeToggle";
import { UserAvatar } from "@/components/layout/UserAvatar";
import { useAuth } from "@/contexts/AuthContext";
import { useLogout } from "@/hooks/useLogout";

export function RoundCreateHeader() {
  const { user } = useAuth();
  const logout = useLogout();

  return (
    <header className="sticky top-0 z-40 border-b border-border bg-header backdrop-blur-md">
      <div className="flex h-15 items-center gap-3 px-4 md:h-16 md:gap-3.5 md:px-[22px]">
        <Link to="/" aria-label="trypto 홈" className="pressable mr-auto">
          <Logo />
        </Link>
        <ThemeToggle />
        {user && (
          <span className="hidden items-center gap-2 text-sm font-bold md:flex">
            <UserAvatar />
            <span className="max-w-40 truncate">{user.nickname}</span>
          </span>
        )}
        <button
          type="button"
          onClick={() => void logout()}
          className="pressable h-11 px-1.5 text-sm font-semibold whitespace-nowrap text-muted-foreground"
        >
          로그아웃
        </button>
      </div>
    </header>
  );
}
