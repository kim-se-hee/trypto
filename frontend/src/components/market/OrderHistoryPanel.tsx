import { useState } from "react";
import { Button } from "@/components/ui/button";
import { SegmentedControl } from "@/components/ui/segmented-control";
import { useElementSize } from "@/hooks/useElementSize";
import type { OrderList } from "@/hooks/useOrderList";
import { cancelOrder, type OrderHistoryItem } from "@/lib/api/order-api";
import { toReadableError } from "@/lib/api/types";
import { formatPrice } from "@/lib/formatters";
import { formatQuantity8, formatTotal } from "@/lib/order-format";
import { cn } from "@/lib/utils";

export type OrderHistoryTab = "pending" | "filled";

interface OrderHistoryPanelProps {
  coinSymbol: string;
  baseCurrency: string;
  walletId: number | null;
  pending: OrderList;
  filled: OrderList;
  /** 아직 고르지 않았으면 null. 미체결 주문이 있는지 보고 정한다. */
  tab: OrderHistoryTab | null;
  onTabChange: (tab: OrderHistoryTab) => void;
  onCanceled: () => void;
  needsLogin: boolean;
  compact?: boolean;
  className?: string;
}

interface OrderRow {
  id: number;
  time: string;
  isBuy: boolean;
  type: string;
  price: string;
  quantity: string;
  total: string;
}

function formatOrderTime(iso: string): string {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return "-";
  const pad = (value: number) => String(value).padStart(2, "0");
  return `${pad(date.getMonth() + 1)}-${pad(date.getDate())} ${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

function toRow(order: OrderHistoryItem, baseCurrency: string): OrderRow {
  const price = order.filledPrice ?? order.price ?? 0;
  return {
    id: order.orderId,
    time: formatOrderTime(order.filledAt ?? order.createdAt),
    isBuy: order.side === "BUY",
    type: order.orderType === "MARKET" ? "시장가" : "지정가",
    price: formatPrice(price, baseCurrency),
    quantity: formatQuantity8(order.quantity),
    // 아직 체결되지 않은 주문은 서버가 주는 주문 금액이 비어 있어 가격과 수량으로 구한다.
    total: formatTotal(order.status === "FILLED" ? order.orderAmount : price * order.quantity, baseCurrency),
  };
}

// 표가 한눈에 들어오는 최소 폭. 이보다 좁으면 오른쪽 끝의 취소가 잘리므로 목록으로 바꾼다.
const TABLE_MIN_WIDTH = 500;

const TH = "pb-1.5 text-right text-xs font-semibold text-subtle-foreground whitespace-nowrap";
const TD = "h-11 border-t border-divider text-right text-[13.5px] font-semibold whitespace-nowrap";

export function OrderHistoryPanel({
  coinSymbol,
  baseCurrency,
  walletId,
  pending,
  filled,
  tab: chosenTab,
  onTabChange,
  onCanceled,
  needsLogin,
  compact = false,
  className,
}: OrderHistoryPanelProps) {
  const { ref, size } = useElementSize();
  const isListView = compact || (size.width > 0 && size.width < TABLE_MIN_WIDTH);
  const [cancelError, setCancelError] = useState("");
  const [cancelingId, setCancelingId] = useState<number | null>(null);

  // 기다리는 주문이 없으면 체결부터 보여 준다. 로그인이나 라운드가 없으면 정할 것이 없어 미체결로 둔다.
  const tab =
    chosenTab ?? (walletId !== null && pending.isLoaded && pending.items.length === 0 ? "filled" : "pending");
  const isPending = tab === "pending";
  const list = isPending ? pending : filled;
  const rows = list.items.map((order) => toRow(order, baseCurrency));
  const pendingCount = pending.items.length > 0 ? ` ${pending.items.length}${pending.hasNext ? "+" : ""}` : "";

  async function handleCancel(orderId: number) {
    if (walletId === null) return;

    // 마지막 미체결 주문을 취소해도 체결 쪽으로 넘어가지 않고 보던 자리에 머문다.
    onTabChange(tab);
    setCancelingId(orderId);
    setCancelError("");
    try {
      await cancelOrder(orderId, walletId);
    } catch (error) {
      setCancelError(toReadableError(error));
    } finally {
      // 취소가 거절됐다면 그사이 체결됐을 수 있다. 어느 쪽이든 목록을 다시 받아 맞춘다.
      setCancelingId(null);
      onCanceled();
    }
  }

  const cancelButton = (orderId: number) => (
    <button
      type="button"
      disabled={cancelingId !== null}
      onClick={() => void handleCancel(orderId)}
      className={cn(
        "pressable font-bold text-link disabled:pointer-events-none disabled:opacity-50",
        isListView ? "h-11 px-1.5 text-sm" : "h-9 pl-2.5 text-[13px]",
      )}
    >
      취소
    </button>
  );

  const emptyMessage = needsLogin
    ? "로그인하면 내 거래 내역이 여기에 쌓입니다."
    : !list.isLoaded
      ? list.error || "주문 내역을 불러오는 중입니다."
      : isPending
        ? "미체결 주문이 없습니다."
        : "체결된 주문이 없습니다.";
  const error = cancelError || (rows.length > 0 ? list.error : "");

  return (
    <section
      ref={ref}
      aria-label="내 주문"
      className={cn("panel flex flex-col", compact ? "px-4 pt-2.5" : "min-h-[182px] px-6 pt-3.5 pb-2", className)}
    >
      <SegmentedControl<OrderHistoryTab>
        label="주문 상태"
        items={[
          { value: "pending", label: `미체결${pendingCount}` },
          { value: "filled", label: "체결" },
        ]}
        value={tab}
        onChange={onTabChange}
        size={compact ? "lg" : "xs"}
        className={cn("shrink-0", compact ? "-mx-1 mb-2" : "mb-2.5")}
        itemClassName={compact ? "px-[13px] text-[14.5px]" : "text-sm"}
      />

      {rows.length === 0 ? (
        <p className="py-6 text-center text-sm font-medium text-muted-foreground">{emptyMessage}</p>
      ) : (
        <div className={cn("no-scrollbar min-h-0", !compact && "overflow-auto")}>
          {isListView ? (
            <ul>
              {rows.map((row) => (
                <li key={row.id} className="flex min-h-[58px] items-center gap-3 border-t border-divider">
                  <div className="min-w-0 flex-1">
                    <p className="text-[15px] font-bold">
                      {row.isBuy ? "매수" : "매도"} {row.price}
                    </p>
                    <p className="text-[13px] font-medium text-muted-foreground">
                      {row.type}, {row.quantity} {coinSymbol}
                    </p>
                  </div>
                  {isPending ? (
                    cancelButton(row.id)
                  ) : (
                    <span className="text-[13px] font-medium text-muted-foreground">{row.time}</span>
                  )}
                </li>
              ))}
            </ul>
          ) : (
            <table className="w-full border-separate border-spacing-0">
              <thead>
                <tr>
                  <th scope="col" className={cn(TH, "text-left")}>
                    {isPending ? "주문 시각" : "체결 시각"}
                  </th>
                  <th scope="col" className={cn(TH, "text-left")}>구분</th>
                  <th scope="col" className={cn(TH, "text-left")}>유형</th>
                  <th scope="col" className={TH}>가격({baseCurrency})</th>
                  <th scope="col" className={cn(TH, "pl-3")}>수량({coinSymbol})</th>
                  <th scope="col" className={cn(TH, "pl-3")}>총액({baseCurrency})</th>
                  {isPending && <th scope="col" className={TH}>취소</th>}
                </tr>
              </thead>
              <tbody>
                {rows.map((row) => (
                  <tr key={row.id}>
                    <td className={cn(TD, "text-left font-medium text-muted-foreground")}>{row.time}</td>
                    <td className={cn(TD, "text-left")}>
                      <span
                        className={cn(
                          "rounded-full px-[9px] py-[3px] text-[12.5px] font-bold",
                          row.isBuy
                            ? "bg-primary-soft text-primary-soft-foreground"
                            : "bg-negative-soft text-negative",
                        )}
                      >
                        {row.isBuy ? "매수" : "매도"}
                      </span>
                    </td>
                    <td className={cn(TD, "text-left font-medium text-muted-foreground")}>{row.type}</td>
                    <td className={TD}>{row.price}</td>
                    <td className={cn(TD, "pl-3")}>{row.quantity}</td>
                    <td className={cn(TD, "pl-3")}>{row.total}</td>
                    {isPending && <td className={TD}>{cancelButton(row.id)}</td>}
                  </tr>
                ))}
              </tbody>
            </table>
          )}

          {list.hasNext && (
            <Button
              variant="link"
              size="sm"
              className="w-full"
              disabled={list.isLoadingMore}
              onClick={() => void list.loadMore()}
            >
              더 보기
            </Button>
          )}
        </div>
      )}

      {error && (
        <p role="alert" className="pb-3 text-[13px] font-semibold text-negative">
          {error}
        </p>
      )}
    </section>
  );
}
