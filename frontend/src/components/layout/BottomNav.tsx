import { NavLinkItem } from "./NavLinkItem";
import { NAV_ITEMS } from "./nav-items";

/** 좁은 화면의 아래 메뉴. 넓은 화면에서는 같은 메뉴가 헤더에 있다. */
export function BottomNav() {
  return (
    <nav
      aria-label="주요 메뉴"
      className="fixed inset-x-0 bottom-0 z-40 grid grid-cols-5 gap-0.5 rounded-t-[26px] border-t border-border bg-card px-2.5 pt-2 pb-[max(0.5rem,env(safe-area-inset-bottom))] md:hidden"
    >
      {NAV_ITEMS.map((item) => (
        <NavLinkItem
          key={item.path}
          item={item}
          className="flex h-[54px] min-w-0 flex-col items-center justify-center gap-0.5 rounded-[18px] text-xs font-bold whitespace-nowrap"
        >
          {() => (
            <>
              <svg viewBox="0 0 24 24" aria-hidden="true" className="size-[22px]">
                {item.icon}
              </svg>
              {item.label}
            </>
          )}
        </NavLinkItem>
      ))}
    </nav>
  );
}
