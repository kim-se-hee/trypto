import type { ReactNode } from "react";

export interface NavItem {
  path: string;
  label: string;
  icon: ReactNode;
  /** 내 데이터를 담는 탭. 로그인 전에는 잠긴 상태로 낸다. */
  requiresAuth?: boolean;
}

const stroke = {
  fill: "none",
  stroke: "currentColor",
  strokeLinecap: "round",
  strokeLinejoin: "round",
} as const;

export const NAV_ITEMS: NavItem[] = [
  {
    path: "/market",
    label: "마켓",
    icon: (
      <>
        <path d="M7 4v3M7 16v4M17 4v5M17 17v3" strokeWidth="2.6" {...stroke} />
        <rect x="4" y="7" width="6" height="9" rx="2.4" fill="currentColor" />
        <rect x="14" y="9" width="6" height="8" rx="2.4" fill="currentColor" />
      </>
    ),
  },
  {
    path: "/portfolio",
    label: "포트폴리오",
    requiresAuth: true,
    icon: (
      <>
        <path d="M11 4.2A8.2 8.2 0 1 0 19.8 13H13a2 2 0 0 1-2-2z" fill="currentColor" />
        <path d="M14 3.4a7.6 7.6 0 0 1 6.6 6.6H15a1 1 0 0 1-1-1z" fill="currentColor" />
      </>
    ),
  },
  {
    path: "/wallet",
    label: "입출금",
    requiresAuth: true,
    icon: (
      <path
        d="M5 8.5h12.5M14 4.8l4 3.7-4 3.7M19 16H6.5M10 12.3 6 16l4 3.7"
        strokeWidth="2.6"
        {...stroke}
      />
    ),
  },
  {
    path: "/ranking",
    label: "랭킹",
    icon: (
      <>
        <path d="M7 4h10v5a5 5 0 0 1-10 0z" fill="currentColor" />
        <path d="M7 6H4.4c0 3 1 4.6 3.2 5M17 6h2.6c0 3-1 4.6-3.2 5M12 14v3" strokeWidth="2.2" {...stroke} />
        <rect x="7.5" y="16.8" width="9" height="3.6" rx="1.6" fill="currentColor" />
      </>
    ),
  },
  {
    path: "/regret",
    label: "투자 복기",
    requiresAuth: true,
    icon: (
      <>
        <path d="M5 5v5h5M5.6 10A7.4 7.4 0 1 1 4.8 14" strokeWidth="2.6" {...stroke} />
        <path d="M12 9v3.6l2.4 1.6" strokeWidth="2.4" {...stroke} />
      </>
    ),
  },
];
