import { useId, useRef, useState } from "react";
import { OrderField } from "@/components/market/OrderField";
import { Button } from "@/components/ui/button";
import { createIdempotencyKey } from "@/lib/api/round-api";
import { createTransfer, type TransferHistoryItem } from "@/lib/api/transfer-api";
import { toReadableError } from "@/lib/api/types";
import { withDirection } from "@/lib/hangul";
import { floorTo, formatQuantityTrimmed, QUANTITY_SCALE } from "@/lib/order-format";
import type { WalletAsset } from "@/lib/types/wallet";
import { cn } from "@/lib/utils";

export interface WithdrawDestination {
  walletId: number;
  name: string;
  /** 이 코인을 취급하지 않는 거래소로는 보낼 수 없다. */
  isListed: boolean;
}

interface WithdrawFormProps {
  asset: WalletAsset;
  fromWalletId: number;
  /** 이 라운드의 다른 거래소 지갑 */
  destinations: WithdrawDestination[];
  onWithdrawn: (fromWalletId: number, transfer: TransferHistoryItem) => void;
}

function parseAmount(text: string): number {
  const parsed = Number(text.replaceAll(",", ""));
  return Number.isFinite(parsed) ? floorTo(parsed, QUANTITY_SCALE) : 0;
}

/** 다른 거래소로 코인을 보내는 칸. 제목은 놓이는 자리마다 달라 밖에서 붙인다. */
export function WithdrawForm({ asset, fromWalletId, destinations, onWithdrawn }: WithdrawFormProps) {
  const { coinId, coinSymbol, available } = asset;
  const groupName = useId();
  const [chosenWalletId, setChosenWalletId] = useState<number | null>(null);
  const [amount, setAmount] = useState("");
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [isSubmitting, setIsSubmitting] = useState(false);
  // 응답을 못 받고 다시 누르면 앞선 출금이 이미 처리됐을 수 있다. 내용이 같으면 같은 키로 보내 두 번 나가지 않게 한다.
  const attemptRef = useRef<{ content: string; idempotencyKey: string } | null>(null);

  const sendable = destinations.filter((destination) => destination.isListed);
  const destination = sendable.find(({ walletId }) => walletId === chosenWalletId) ?? sendable[0] ?? null;
  const unlistedNames = destinations.filter(({ isListed }) => !isListed).map(({ name }) => name);

  const changeAmount = (text: string) => {
    setAmount(text);
    setError("");
  };

  async function handleSubmit() {
    if (!destination) return;

    const quantity = parseAmount(amount);
    setNotice("");
    if (quantity <= 0) return setError("수량을 입력해 주세요.");
    if (quantity > available) return setError("출금 가능 수량보다 많습니다.");

    const content = `${destination.walletId}:${quantity}`;
    if (attemptRef.current?.content !== content) {
      attemptRef.current = { content, idempotencyKey: createIdempotencyKey() };
    }

    setError("");
    setIsSubmitting(true);
    try {
      const { transferId, status } = await createTransfer({
        idempotencyKey: attemptRef.current.idempotencyKey,
        fromWalletId,
        toWalletId: destination.walletId,
        coinId,
        amount: quantity,
      });

      attemptRef.current = null;
      const now = new Date().toISOString();
      onWithdrawn(fromWalletId, {
        transferId,
        type: "WITHDRAW",
        counterpartWalletId: destination.walletId,
        coinId,
        coinSymbol,
        amount: quantity,
        status,
        createdAt: now,
        completedAt: now,
      });
      setAmount("");
      setNotice(`${withDirection(destination.name)} ${formatQuantityTrimmed(quantity)} ${coinSymbol}`);
    } catch (cause) {
      setError(toReadableError(cause));
    } finally {
      setIsSubmitting(false);
    }
  }

  return (
    <form
      noValidate
      onSubmit={(event) => {
        event.preventDefault();
        void handleSubmit();
      }}
    >
      <fieldset className="min-w-0">
        <legend className="mx-0.5 mb-2 text-[13.5px] font-semibold text-muted-foreground">보낼 곳</legend>
        {destinations.length === 0 ? (
          <p className="mx-0.5 text-sm font-medium text-muted-foreground">보낼 수 있는 다른 거래소가 없습니다.</p>
        ) : (
          <div className="grid auto-cols-fr grid-flow-col gap-[7px]">
            {destinations.map(({ walletId, name, isListed }) => {
              const isChosen = walletId === destination?.walletId;
              return (
                <label
                  key={walletId}
                  className={cn(
                    "pressable relative flex h-[46px] items-center justify-center rounded-[14px] px-1.5 text-[14.5px] whitespace-nowrap has-focus-visible:ring-[3px] has-focus-visible:ring-ring",
                    isChosen ? "border-2 border-link bg-accent font-bold" : "border border-input font-semibold",
                    isListed ? "cursor-pointer" : "pointer-events-none opacity-[.42]",
                  )}
                >
                  <input
                    type="radio"
                    name={groupName}
                    className="absolute inset-0 opacity-0"
                    checked={isChosen}
                    disabled={!isListed}
                    onChange={() => setChosenWalletId(walletId)}
                  />
                  {name}
                </label>
              );
            })}
          </div>
        )}
        {unlistedNames.length > 0 && (
          <p className="mx-0.5 mt-2 text-[13px] font-medium text-muted-foreground">
            {unlistedNames.join(", ")}에는 상장되지 않은 코인입니다.
          </p>
        )}
      </fieldset>

      <OrderField
        label="수량"
        value={amount}
        onChange={changeAmount}
        className="mt-3 h-[52px] rounded-2xl pr-[7px] pl-3.5"
        inputClassName="text-lg"
        suffix={
          <>
            <span className="shrink-0 text-[13.5px] font-semibold text-subtle-foreground">{coinSymbol}</span>
            <button
              type="button"
              onClick={() => changeAmount(formatQuantityTrimmed(available))}
              disabled={available <= 0}
              className="pressable ml-2.5 h-9 shrink-0 rounded-[11px] bg-primary-soft px-[13px] text-[13px] font-bold text-primary-soft-foreground disabled:pointer-events-none disabled:opacity-[.42]"
            >
              최대
            </button>
          </>
        }
      />

      <p className="mx-[3px] mt-[9px] mb-3.5 flex justify-between gap-2 text-[13px] font-medium text-muted-foreground">
        출금 가능
        <span className="font-bold text-foreground">
          {formatQuantityTrimmed(available)} {coinSymbol}
        </span>
      </p>

      {error && (
        <p role="alert" className="mx-0.5 mb-3 text-[13.5px] font-bold text-negative">
          {error}
        </p>
      )}
      {notice && (
        <div role="status" className="mb-3 rounded-[17px] bg-primary-soft px-4 py-3 text-primary-soft-foreground">
          <p className="text-sm font-bold">출금이 완료되었습니다.</p>
          <p className="mt-0.5 text-[13px] font-medium">{notice}</p>
        </div>
      )}

      <Button
        type="submit"
        size="lg"
        className="h-[52px] w-full text-lg"
        disabled={isSubmitting || !destination || available <= 0}
      >
        출금하기
      </Button>
    </form>
  );
}
