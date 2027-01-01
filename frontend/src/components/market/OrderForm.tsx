import { useCallback, useEffect, useRef, useState } from "react";
import { OrderField } from "@/components/market/OrderField";
import { Button } from "@/components/ui/button";
import { SegmentedControl } from "@/components/ui/segmented-control";
import type { OrderTargetFailure, OrderTargetIds } from "@/lib/api/id-mapping";
import { placeOrder, type OrderSide, type PlaceOrderResult } from "@/lib/api/order-api";
import { createIdempotencyKey } from "@/lib/api/round-api";
import { toReadableError } from "@/lib/api/types";
import { amountDigits, floorTo, formatQuantity8, formatTotal, QUANTITY_SCALE } from "@/lib/order-format";
import { stepPrice } from "@/lib/price-step";
import { priceStepsOf, type CoinData, type Exchange } from "@/lib/types/coins";
import { cn } from "@/lib/utils";

type OrderType = "limit" | "market";

/** 방금 넣은 주문의 결과 안내. 응답을 기다리는 사이 코인을 옮겨도 어긋나지 않게 주문 당시의 코인·통화를 담는다. */
interface OrderNotice {
  orderId: number;
  side: OrderSide;
  isFilled: boolean;
  quantity: number;
  price: number;
  coinSymbol: string;
  baseCurrency: string;
}

interface OrderFormProps {
  exchange: Exchange;
  coin: CoinData;
  side: OrderSide;
  onSideChange: (side: OrderSide) => void;
  target: OrderTargetIds | null;
  failure: OrderTargetFailure | null;
  available: { buy: number; sell: number };
  /** 아직 금액을 모르는 동안에는 비율 버튼을 막는다. 누르면 0 이 들어간다. */
  isAvailabilityLoading: boolean;
  availabilityError: string;
  /** 지정가로 넣어 둔 주문이 체결됐을 때 그 주문 번호 */
  filledOrder: { orderId: number; price: number } | null;
  onOrdered: (result: PlaceOrderResult) => void;
  /** 비로그인 상태에서 주문을 누른 순간. 값을 다 채워 둔 채로 로그인만 물어본다. */
  onRequireLogin: () => void;
  /** 아래에서 올라오는 창에 넣을 때. 초기화 대신 닫기 버튼이 들어간다. */
  onClose?: () => void;
}

const RATIOS = [10, 25, 50, 100];

// 가격은 1 미만 코인도 있으므로 자릿수를 자르지 않고 소수 8자리까지 그대로 보여준다.
function formatInput(value: number, digits = 8): string {
  return value.toLocaleString("ko-KR", { maximumFractionDigits: digits });
}

function parseNumber(value: string): number {
  const parsed = Number(value.replaceAll(",", ""));
  return Number.isFinite(parsed) ? parsed : 0;
}

/**
 * 매수 100%의 최대 주문 금액. 서버가 주문 금액 + 수수료를 잠그므로 수수료 몫을 미리 비워둔다.
 * KRW는 서버가 수수료를 정수 원으로 내림 절삭하므로 X + floor(X × 요율) ≤ 잔고인 최대 정수 X를 찾고,
 * USDT는 8자리 수수료 그대로라 잔고 / (1 + 요율) 내림으로 충분하다.
 */
function maxBuyAmount(available: number, feeRate: number, baseCurrency: string): number {
  let max = floorTo(available / (1 + feeRate), amountDigits(baseCurrency));
  if (baseCurrency !== "KRW") return max;
  while (max + 1 + Math.floor((max + 1) * feeRate) <= available) {
    max += 1;
  }
  return max;
}

const FAILURE_MESSAGES: Partial<Record<OrderTargetFailure, string>> = {
  COIN_UNLISTED: "이 코인은 아직 주문할 수 없습니다.",
  LOOKUP_FAILED: "주문 정보를 불러오지 못했습니다. 잠시 후 다시 시도해 주세요.",
};

export function OrderForm({
  exchange,
  coin,
  side,
  onSideChange,
  target,
  failure,
  available,
  isAvailabilityLoading,
  availabilityError,
  filledOrder,
  onOrdered,
  onRequireLogin,
  onClose,
}: OrderFormProps) {
  const { baseCurrency, feeRate, minOrderAmount } = exchange;
  const { symbol, currentPrice } = coin;
  const priceSteps = priceStepsOf(exchange, coin);
  const isSheet = onClose !== undefined;
  const isBuy = side === "BUY";

  const [orderType, setOrderType] = useState<OrderType>("limit");
  const [price, setPrice] = useState("");
  const [quantity, setQuantity] = useState("");
  const [amount, setAmount] = useState("");
  const [submitError, setSubmitError] = useState("");
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [notice, setNotice] = useState<OrderNotice | null>(null);

  const isMarket = orderType === "market";
  const showQuantity = !isMarket || !isBuy;
  const showAmount = !isMarket || isBuy;
  const amountScale = amountDigits(baseCurrency);
  const orderPrice = (!isMarket && parseNumber(price)) || currentPrice;
  const needsLogin = failure === "UNAUTHENTICATED";

  // 지정가 입력 편의를 위해 가격 칸을 현재가로 미리 채운다. 사용자가 만진 값은 시세 갱신으로 덮어쓰지 않는다.
  const currentPriceRef = useRef(currentPrice);
  useEffect(() => {
    currentPriceRef.current = currentPrice;
  }, [currentPrice]);

  // 입력을 처음 상태로 돌린다. 가격은 비워 두지 않고 지금 시세로 다시 채워 바로 이어서 주문할 수 있게 한다.
  const resetInputs = useCallback(() => {
    setPrice(currentPriceRef.current > 0 ? formatInput(currentPriceRef.current) : "");
    setQuantity("");
    setAmount("");
    setSubmitError("");
  }, []);

  useEffect(() => {
    resetInputs();
    setNotice(null);
  }, [symbol, target, side, resetInputs]);

  // 코인을 고른 시점에 시세가 아직 없었다면 첫 시세가 도착할 때 한 번 채운다.
  const hasPrice = currentPrice > 0;
  useEffect(() => {
    if (!hasPrice) return;
    setPrice((previous) => previous || formatInput(currentPriceRef.current));
  }, [hasPrice]);

  // '등록되었습니다' 안내가 떠 있는 동안 그 주문이 체결되면 안내도 체결로 바꾼다.
  const shownNotice =
    notice && filledOrder?.orderId === notice.orderId
      ? { ...notice, isFilled: true, price: filledOrder.price }
      : notice;

  // 화면 불변식: 수량 × 가격 = 총액. 가격·수량을 고치면 총액을, 총액을 고치면 수량을 다시 계산한다.
  const changePrice = (text: string) => {
    setPrice(text);
    const nextPrice = parseNumber(text);
    const currentQuantity = parseNumber(quantity);
    if (nextPrice > 0 && currentQuantity > 0) {
      setAmount(formatInput(floorTo(currentQuantity * nextPrice, amountScale)));
    }
  };

  const movePrice = (direction: 1 | -1) => {
    if (orderPrice > 0) changePrice(formatInput(stepPrice(orderPrice, direction, priceSteps)));
  };

  const changeQuantity = (text: string) => {
    setQuantity(text);
    if (isMarket) return;
    const next = parseNumber(text);
    setAmount(next > 0 ? formatInput(floorTo(next * orderPrice, amountScale)) : "");
  };

  const changeAmount = (text: string) => {
    setAmount(text);
    if (isMarket) return;
    const next = parseNumber(text);
    setQuantity(next > 0 && orderPrice > 0 ? formatInput(floorTo(next / orderPrice, QUANTITY_SCALE)) : "");
  };

  // 시장가에서는 총액(매수)이나 수량(매도) 하나만 적는다. 지정가로 돌아오면 나머지 한 칸을 채워 맞춘다.
  const changeOrderType = (next: OrderType) => {
    setOrderType(next);
    if (next !== "limit") return;
    const limitPrice = parseNumber(price);
    if (limitPrice <= 0) return;
    if (isBuy) {
      const total = parseNumber(amount);
      if (total > 0) setQuantity(formatInput(floorTo(total / limitPrice, QUANTITY_SCALE)));
    } else {
      const count = parseNumber(quantity);
      if (count > 0) setAmount(formatInput(floorTo(count * limitPrice, amountScale)));
    }
  };

  const fillRatio = (ratio: number) => {
    if (isBuy) {
      // 100%만 수수료 몫을 비워 최대 금액을 잡는다. 그 미만 비율은 수수료 이상의 여유가 남아 그대로 둔다.
      const next =
        ratio === 100
          ? maxBuyAmount(available.buy, feeRate, baseCurrency)
          : floorTo((available.buy * ratio) / 100, amountScale);
      changeAmount(formatInput(next));
      return;
    }

    // 수량을 반올림하면 실잔고보다 큰 값이 제출되어 거절되므로 항상 내림한다.
    // 비율을 먼저 나눠야 100%가 정확히 1이 된다. 잔고에 100을 곱했다 나누면 0.0007 이 0.00069999 로 줄어든다.
    changeQuantity(formatInput(floorTo(available.sell * (ratio / 100), QUANTITY_SCALE)));
  };

  const validate = (): string => {
    if (!isMarket && parseNumber(price) <= 0) return "가격을 입력해 주세요.";
    if (isMarket && isBuy && parseNumber(amount) <= 0) return "총액을 입력해 주세요.";
    if (!(isMarket && isBuy) && parseNumber(quantity) <= 0) return "수량을 입력해 주세요.";
    return "";
  };

  async function handleSubmit() {
    if (needsLogin) {
      onRequireLogin();
      return;
    }
    if (!target) return;

    setNotice(null);
    const invalid = validate();
    setSubmitError(invalid);
    if (invalid) return;

    const isMarketBuy = isMarket && isBuy;
    setIsSubmitting(true);
    try {
      const result = await placeOrder({
        clientOrderId: createIdempotencyKey(),
        walletId: target.walletId,
        exchangeCoinId: target.exchangeCoinId,
        side,
        orderType: isMarket ? "MARKET" : "LIMIT",
        volume: isMarketBuy ? undefined : parseNumber(quantity),
        price: isMarket ? (isMarketBuy ? parseNumber(amount) : undefined) : parseNumber(price),
      });

      resetInputs();
      setNotice({
        orderId: result.orderId,
        side,
        isFilled: result.status === "FILLED",
        quantity: result.quantity,
        price: result.filledPrice ?? result.price ?? 0,
        coinSymbol: symbol,
        baseCurrency,
      });
      onOrdered(result);
    } catch (error) {
      setSubmitError(toReadableError(error));
    } finally {
      setIsSubmitting(false);
    }
  }

  const fieldClass = isSheet ? "h-[52px]" : undefined;
  const message = submitError || (failure && FAILURE_MESSAGES[failure]) || availabilityError;

  const ratioButtons = (
    <div className="grid grid-cols-4 gap-1.5">
      {RATIOS.map((ratio) => (
        <button
          key={ratio}
          type="button"
          onClick={() => fillRatio(ratio)}
          disabled={isAvailabilityLoading}
          className={cn(
            "pressable rounded-xl bg-primary-soft text-[13.5px] font-bold text-primary-soft-foreground",
            isSheet ? "h-10" : "h-9",
          )}
        >
          {ratio}%
        </button>
      ))}
    </div>
  );

  const amountField = (
    <OrderField label="총액" value={amount} onChange={changeAmount} suffix={baseCurrency} className={fieldClass} />
  );

  const availableText = (
    <span className="text-[15px] font-bold text-foreground">
      {isAvailabilityLoading
        ? "-"
        : isBuy
          ? formatTotal(available.buy, baseCurrency)
          : formatQuantity8(available.sell)}{" "}
      <span className="text-xs font-semibold text-subtle-foreground">{isBuy ? baseCurrency : symbol}</span>
    </span>
  );

  const submitButton = (
    <Button
      size="lg"
      variant={isBuy ? "default" : "destructive"}
      className={cn("w-full text-xl", isSheet && "flex-[2.2]")}
      onClick={() => void handleSubmit()}
      disabled={isSubmitting || (!target && !needsLogin)}
    >
      {isBuy ? "매수" : "매도"}
    </Button>
  );

  return (
    <div className={cn("flex flex-col", isSheet ? "gap-[9px]" : "gap-2.5")}>
      <SegmentedControl<OrderSide>
        label="매수와 매도"
        fullWidth
        size="lg"
        itemClassName="text-[17px]"
        items={[
          { value: "BUY", label: "매수", tone: "primary" },
          { value: "SELL", label: "매도", tone: "destructive" },
        ]}
        value={side}
        onChange={onSideChange}
      />

      {isSheet ? (
        <>
          <SegmentedControl<OrderType>
            label="주문 방식"
            fullWidth
            size="sm"
            itemClassName="h-9 text-[15px]"
            items={ORDER_TYPES}
            value={orderType}
            onChange={changeOrderType}
          />
          <p className="mx-1 my-0.5 flex items-center justify-between text-[13.5px] font-semibold text-muted-foreground">
            주문 가능 {availableText}
          </p>
        </>
      ) : (
        <div className="flex items-center justify-between gap-2">
          <div role="group" aria-label="주문 방식" className="-ml-1 flex">
            {ORDER_TYPES.map((type) => (
              <button
                key={type.value}
                type="button"
                aria-pressed={orderType === type.value}
                onClick={() => changeOrderType(type.value)}
                className={cn(
                  "pressable h-9 rounded-xl px-[13px] text-sm font-bold",
                  orderType === type.value ? "bg-accent text-accent-foreground" : "text-muted-foreground",
                )}
              >
                {type.label}
              </button>
            ))}
          </div>
          <p className="min-w-0 text-right leading-tight">
            <span className="block text-xs text-muted-foreground">주문 가능</span>
            {availableText}
          </p>
        </div>
      )}

      {isMarket ? (
        <OrderField
          label="가격"
          value={hasPrice ? formatInput(currentPrice) : "-"}
          suffix="현재가"
          readOnly
          className={fieldClass}
        />
      ) : (
        <OrderField
          label="가격"
          value={price}
          onChange={changePrice}
          className={cn("pr-1.5", fieldClass)}
          suffix={([-1, 1] as const).map((direction) => (
            <button
              key={direction}
              type="button"
              aria-label={direction === 1 ? "가격 올리기" : "가격 내리기"}
              onClick={() => movePrice(direction)}
              disabled={priceSteps.length === 0}
              className={cn(
                "pressable ml-1 shrink-0 rounded-[11px] bg-segment text-lg leading-none font-bold text-link disabled:pointer-events-none disabled:opacity-40",
                isSheet ? "size-10" : "h-9 w-8",
              )}
            >
              {direction === 1 ? "+" : "\u2212"}
            </button>
          ))}
        />
      )}

      {showQuantity && (
        <OrderField label="수량" value={quantity} onChange={changeQuantity} suffix={symbol} className={fieldClass} />
      )}
      {showQuantity ? (
        <>
          {ratioButtons}
          {showAmount && amountField}
        </>
      ) : (
        <>
          {amountField}
          {ratioButtons}
        </>
      )}

      <p className={cn("flex justify-between font-medium text-muted-foreground", isSheet ? "mx-1 my-0.5 text-[13px]" : "text-xs")}>
        <span>수수료 {formatInput(feeRate * 100, 2)}%</span>
        <span>
          최소 주문 {formatInput(minOrderAmount)} {baseCurrency}
        </span>
      </p>

      {message && (
        <p role="alert" className="text-[13.5px] font-bold text-negative">
          {message}
        </p>
      )}

      {shownNotice && (
        <div role="status" className="rounded-[17px] bg-primary-soft px-4 py-3 text-primary-soft-foreground">
          <p className="text-sm font-bold">
            {shownNotice.side === "BUY" ? "매수" : "매도"} 주문이{" "}
            {shownNotice.isFilled ? "체결되었습니다." : "등록되었습니다."}
          </p>
          <p className="mt-0.5 text-[13px] font-medium">
            {formatInput(floorTo(shownNotice.quantity, QUANTITY_SCALE))} {shownNotice.coinSymbol},{" "}
            {shownNotice.isFilled ? "체결가" : "지정가"} {formatInput(shownNotice.price)} {shownNotice.baseCurrency}
          </p>
        </div>
      )}

      {isSheet ? (
        <div className="mt-2.5 flex gap-2">
          <Button variant="ghost" size="lg" className="flex-1 px-4 text-[16.5px]" onClick={onClose}>
            닫기
          </Button>
          {submitButton}
        </div>
      ) : (
        <>
          {submitButton}
          <button
            type="button"
            onClick={() => {
              resetInputs();
              setNotice(null);
            }}
            className="pressable h-8 self-center px-3.5 text-[13px] font-semibold text-muted-foreground"
          >
            초기화
          </button>
        </>
      )}
    </div>
  );
}

const ORDER_TYPES: { value: OrderType; label: string }[] = [
  { value: "limit", label: "지정가" },
  { value: "market", label: "시장가" },
];
