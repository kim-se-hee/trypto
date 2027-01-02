import { apiGet, apiPost } from "./client";
import type { CursorPageResponseDto } from "./types";

export type TransferType = "DEPOSIT" | "WITHDRAW";

export interface CreateTransferRequest {
  /** 같은 송금을 다시 보낼 때 같은 값을 주면 두 번 처리되지 않는다. */
  idempotencyKey: string;
  fromWalletId: number;
  toWalletId: number;
  coinId: number;
  amount: number;
}

export interface TransferCoinResponse {
  transferId: number;
  status: string;
}

export interface TransferHistoryItem {
  transferId: number;
  type: TransferType;
  /** 출금이면 받은 지갑, 입금이면 보낸 지갑 */
  counterpartWalletId: number;
  coinId: number;
  coinSymbol: string;
  amount: number;
  status: string;
  createdAt: string;
  completedAt: string | null;
}

export function createTransfer(params: CreateTransferRequest): Promise<TransferCoinResponse> {
  return apiPost<TransferCoinResponse>("/api/transfers", params);
}

export function getTransferHistory(
  walletId: number,
  params: { type?: TransferType; cursorTransferId?: number; size: number },
): Promise<CursorPageResponseDto<TransferHistoryItem>> {
  return apiGet<CursorPageResponseDto<TransferHistoryItem>>(`/api/wallets/${walletId}/transfers`, params);
}
