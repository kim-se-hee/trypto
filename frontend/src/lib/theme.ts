export type Theme = "light" | "dark";

// 저장 키와 색은 index.html 의 첫 화면 스크립트와 같아야 한다. 그쪽은 번들보다 먼저 돌아 이 파일을 쓰지 못한다.
const STORAGE_KEY = "trypto-theme";

/** 모바일 브라우저 주소창 색. 화면 바탕(--background)과 맞춘다. */
const BROWSER_BAR_COLOR: Record<Theme, string> = {
  light: "#EAF1FF",
  dark: "#150D36",
};

/** 지금 화면에 적용된 테마. 첫 화면 스크립트가 이미 <html> 에 정해 두었다. */
export function currentTheme(): Theme {
  return document.documentElement.classList.contains("dark") ? "dark" : "light";
}

export function applyTheme(theme: Theme): void {
  document.documentElement.classList.toggle("dark", theme === "dark");
  document
    .querySelector('meta[name="theme-color"]')
    ?.setAttribute("content", BROWSER_BAR_COLOR[theme]);
}

export function saveTheme(theme: Theme): void {
  try {
    localStorage.setItem(STORAGE_KEY, theme);
  } catch {
    // 저장소가 막힌 브라우저에서도 이번 방문 동안은 바뀐 채로 쓴다.
  }
}
