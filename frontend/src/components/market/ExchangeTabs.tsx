import { SegmentedControl } from "@/components/ui/segmented-control";

export interface ExchangeTabItem {
  id: string;
  name: string;
  baseCurrency: string;
}

interface ExchangeTabsProps {
  exchanges: ExchangeTabItem[];
  selected: string;
  onSelect: (exchangeId: string) => void;
}

export function ExchangeTabs({ exchanges, selected, onSelect }: ExchangeTabsProps) {
  return (
    <SegmentedControl
      label="거래소"
      tone="brand"
      items={exchanges.map((exchange) => ({ value: exchange.id, label: exchange.name }))}
      value={selected}
      onChange={onSelect}
    />
  );
}
