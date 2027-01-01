import { useCallback, useState } from "react";

interface ElementSize {
  width: number;
  height: number;
}

/** 요소의 실제 크기를 따라간다. 돌려준 ref 를 재고 싶은 요소에 단다. */
export function useElementSize() {
  const [size, setSize] = useState<ElementSize>({ width: 0, height: 0 });

  const ref = useCallback((element: HTMLElement | null) => {
    if (!element) return;

    const observer = new ResizeObserver(([entry]) => {
      const { width, height } = entry.contentRect;
      setSize({ width, height });
    });
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  return { ref, size };
}
