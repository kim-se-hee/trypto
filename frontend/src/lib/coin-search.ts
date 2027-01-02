import { isChosungQuery, toChosung, toJamo } from "@/lib/hangul";

interface SearchableCoin {
  symbol: string;
  name: string;
}

/** 심볼마다 이름을 초성과 자모로 풀어 둔 것 */
export type CoinSearchIndex = ReadonlyMap<string, { chosung: string; jamo: string }>;

/** 코인 이름의 초성·자모는 시세가 갱신돼도 변하지 않는다. 목록을 받아올 때 한 번만 풀어 둔다. */
export function buildCoinSearchIndex(coins: SearchableCoin[]): CoinSearchIndex {
  return new Map(
    coins.map(({ symbol, name }) => [
      symbol,
      { chosung: toChosung(name).toLowerCase(), jamo: toJamo(name).toLowerCase() },
    ]),
  );
}

/** 검색어에 맞는 심볼인지 가리는 함수를 만든다. 검색어가 비어 있으면 null. */
export function createCoinMatcher(
  searchQuery: string,
  searchIndex: CoinSearchIndex,
): ((symbol: string) => boolean) | null {
  const query = searchQuery.trim().toLowerCase();
  if (!query) return null;

  const chosungQuery = isChosungQuery(query);
  const jamoQuery = toJamo(query);
  return (symbol) => {
    if (symbol.toLowerCase().includes(query)) return true;

    const index = searchIndex.get(symbol);
    if (!index) return false;

    // 자음만 친 'ㅂㅌ' 은 이름 원문에 없는 글자다. 초성을 앞에서부터 맞춘다.
    // 그 밖의 입력은 조합 중이든 완성됐든 자모로 풀어서 부분 일치를 본다.
    return chosungQuery ? index.chosung.startsWith(query) : index.jamo.includes(jamoQuery);
  };
}
