import { useCallback, useMemo, useState, type ReactNode } from "react";
import { applyTheme, currentTheme, saveTheme, type Theme } from "@/lib/theme";
import { ThemeContext } from "./ThemeContext";

/** 고르기 전에는 기기 설정을 따르고, 한 번 바꾸면 그 선택을 기억한다. */
export function ThemeProvider({ children }: { children: ReactNode }) {
  const [theme, setTheme] = useState<Theme>(currentTheme);

  const toggleTheme = useCallback(() => {
    const next: Theme = theme === "dark" ? "light" : "dark";
    applyTheme(next);
    saveTheme(next);
    setTheme(next);
  }, [theme]);

  const value = useMemo(() => ({ theme, toggleTheme }), [theme, toggleTheme]);

  return <ThemeContext.Provider value={value}>{children}</ThemeContext.Provider>;
}
