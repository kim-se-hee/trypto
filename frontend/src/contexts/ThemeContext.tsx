import { createContext, useContext } from "react";
import type { Theme } from "@/lib/theme";

// 컴포넌트(ThemeProvider)는 같은 파일에 두지 않는다. AuthContext 와 같은 이유다.

export interface ThemeContextValue {
  theme: Theme;
  toggleTheme: () => void;
}

export const ThemeContext = createContext<ThemeContextValue | null>(null);

export function useTheme(): ThemeContextValue {
  const ctx = useContext(ThemeContext);
  if (!ctx) throw new Error("useTheme must be used within ThemeProvider");
  return ctx;
}
