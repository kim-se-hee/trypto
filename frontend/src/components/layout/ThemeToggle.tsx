import { useTheme } from "@/contexts/ThemeContext";
import { cn } from "@/lib/utils";

export function ThemeToggle() {
  const { theme, toggleTheme } = useTheme();
  const isDark = theme === "dark";

  return (
    <button
      type="button"
      onClick={toggleTheme}
      aria-label={isDark ? "라이트 모드로 바꾸기" : "다크 모드로 바꾸기"}
      className="pressable flex h-11 w-16 shrink-0 items-center"
    >
      <span
        className={cn(
          "relative block h-[34px] w-16 rounded-full border border-input",
          isDark ? "bg-muted" : "bg-primary-soft",
        )}
      >
        <span
          className={cn(
            "absolute top-[3px] left-[3px] flex size-[26px] items-center justify-center rounded-full transition-transform duration-150 motion-reduce:transition-none",
            isDark
              ? "translate-x-[30px] bg-brand text-brand-foreground"
              : "bg-highlight text-highlight-foreground",
          )}
        >
          <svg viewBox="0 0 24 24" fill="none" aria-hidden="true" className="size-4">
            {isDark ? (
              <path d="M20 14.6A8.4 8.4 0 0 1 9.4 4a8.4 8.4 0 1 0 10.6 10.6Z" fill="currentColor" />
            ) : (
              <>
                <circle cx="12" cy="12" r="4.6" fill="currentColor" />
                <path
                  d="M12 2.6v2.2M12 19.2v2.2M2.6 12h2.2M19.2 12h2.2M5.4 5.4l1.5 1.5M17.1 17.1l1.5 1.5M18.6 5.4l-1.5 1.5M6.9 17.1l-1.5 1.5"
                  stroke="currentColor"
                  strokeWidth="2.2"
                  strokeLinecap="round"
                />
              </>
            )}
          </svg>
        </span>
      </span>
    </button>
  );
}
