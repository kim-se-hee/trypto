import { useCallback, useMemo, useState } from "react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { AppShell } from "@/components/layout/AppShell";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { NoticePanel } from "@/components/ui/notice-panel";
import { SegmentedControl } from "@/components/ui/segmented-control";
import { TransferHistoryPanel } from "@/components/wallet/TransferHistoryPanel";
import { WalletAssetTable } from "@/components/wallet/WalletAssetTable";
import { WalletSummaryCard } from "@/components/wallet/WalletSummaryCard";
import { WithdrawForm } from "@/components/wallet/WithdrawForm";
import { useAuth } from "@/contexts/AuthContext";
import { useRound } from "@/contexts/RoundContext";
import { useIsNarrow } from "@/hooks/useMediaQuery";
import { useTransferHistory, type TransferFilter } from "@/hooks/useTransferHistory";
import { useWallet } from "@/hooks/useWallet";
import type { TransferHistoryItem } from "@/lib/api/transfer-api";
import { EXCHANGES } from "@/lib/types/coins";
import { cn } from "@/lib/utils";
import { valuateAssets } from "@/lib/wallet";

export function WalletPage() {
  const navigate = useNavigate();
  const [searchParams, setSearchParams] = useSearchParams();
  const isNarrow = useIsNarrow();
  const { user } = useAuth();
  const { activeRound, isCoinListed } = useRound();

  const wallets = activeRound?.wallets ?? [];
  const exchanges = EXCHANGES.flatMap((exchange) => {
    const roundWallet = wallets.find((w) => w.exchangeId === exchange.id);
    return roundWallet ? [{ ...exchange, roundWallet }] : [];
  });
  const exchange = exchanges.find((e) => e.key === searchParams.get("exchange")) ?? exchanges[0] ?? null;
  const roundWallet = exchange?.roundWallet ?? null;
  const walletId = roundWallet?.walletId ?? null;

  // 거래소를 옮겨도 숨긴 채로 둔다.
  const [isAmountVisible, setIsAmountVisible] = useState(true);
  const [filter, setFilter] = useState<TransferFilter>("ALL");
  const { wallet, isLoading, retry, subtract } = useWallet(roundWallet, user?.userId ?? null);
  const history = useTransferHistory(walletId, filter);
  const assets = useMemo(() => (wallet ? valuateAssets(wallet.assets) : []), [wallet]);

  // 어느 지갑에서 고른 것인지 함께 담는다. 거래소를 바꾸면 저절로 '아직 안 고름'으로 돌아간다.
  const [selection, setSelection] = useState<{ walletId: number; coinId: number } | null>(null);
  const chosen = selection?.walletId === walletId ? selection : null;
  const [isSheetOpen, setIsSheetOpen] = useState(false);

  // 넓은 화면은 고르기 전에도 출금 칸을 채워 둔다. 평가금액 순위가 바뀔 때마다 맨 위를 따라가면
  // 수량을 적던 코인이 도중에 바뀌므로 한 번만 골라 고정한다.
  if (!isNarrow && wallet && !chosen && assets[0]?.quantity > 0) {
    setSelection({ walletId: wallet.walletId, coinId: assets[0].coinId });
  }

  const selected = assets.find((asset) => asset.coinId === chosen?.coinId) ?? null;

  const { addWithdrawal } = history;
  const handleWithdrawn = useCallback(
    (fromWalletId: number, transfer: TransferHistoryItem) => {
      subtract(fromWalletId, transfer.coinId, transfer.amount);
      addWithdrawal(fromWalletId, transfer);
    },
    [subtract, addWithdrawal],
  );

  const renderContent = () => {
    if (!exchange) {
      return (
        <NoticePanel
          title="진행 중인 라운드가 없습니다"
          description="라운드를 시작하면 거래소별 잔고가 여기에 나옵니다."
          actionLabel="새 라운드 시작"
          onAction={() => navigate("/round/new")}
          className="md:pt-[76px] md:pb-[84px]"
        />
      );
    }
    if (isLoading) {
      return <p className="py-20 text-center text-sm font-medium text-muted-foreground">잔고를 불러오는 중입니다.</p>;
    }
    if (!wallet) {
      return (
        <NoticePanel
          title="잔고를 불러오지 못했습니다"
          description="잠시 후 다시 시도해 주세요."
          actionLabel="다시 시도"
          onAction={retry}
          className="md:pt-[76px] md:pb-[84px]"
        />
      );
    }

    const summaryCard = (
      <WalletSummaryCard
        wallet={wallet}
        exchangeName={exchange.name}
        isAmountVisible={isAmountVisible}
        onToggleAmount={() => setIsAmountVisible((visible) => !visible)}
        compact={isNarrow}
      />
    );

    const assetTable = (
      <WalletAssetTable
        key={exchange.key}
        assets={assets}
        baseCurrency={wallet.baseCurrency}
        selectedCoinId={isNarrow && !isSheetOpen ? null : (selected?.coinId ?? null)}
        onSelect={(coinId) => {
          setSelection({ walletId: wallet.walletId, coinId });
          setIsSheetOpen(true);
        }}
        compact={isNarrow}
      />
    );

    const withdrawForm = selected && (
      <WithdrawForm
        key={`${exchange.key}:${selected.coinId}`}
        asset={selected}
        fromWalletId={wallet.walletId}
        destinations={exchanges
          .filter((e) => e.id !== exchange.id)
          .map((e) => ({
            walletId: e.roundWallet.walletId,
            name: e.name,
            // 상장 목록을 아직 모르면 막지 않는다. 미상장이면 서버가 거절한다.
            isListed: isCoinListed(e.id, selected.coinId) ?? true,
          }))}
        onWithdrawn={handleWithdrawn}
      />
    );

    const historyPanel = (
      <TransferHistoryPanel
        history={history}
        filter={filter}
        onFilterChange={setFilter}
        walletNames={new Map(exchanges.map((e) => [e.roundWallet.walletId, e.name]))}
        compact={isNarrow}
        className={isNarrow ? undefined : "min-h-0"}
      />
    );

    if (isNarrow) {
      return (
        <>
          {summaryCard}
          {assetTable}
          {historyPanel}
          <Dialog open={isSheetOpen && selected !== null} onOpenChange={setIsSheetOpen}>
            <DialogContent
              showCloseButton={false}
              aria-describedby={undefined}
              className="gap-[18px]"
              // 열자마자 입력칸에 초점이 가면 키보드가 올라와 창을 가린다.
              onOpenAutoFocus={(event) => event.preventDefault()}
            >
              <DialogTitle className="pr-0">{selected?.coinSymbol} 출금</DialogTitle>
              {withdrawForm}
            </DialogContent>
          </Dialog>
        </>
      );
    }

    return (
      <>
        {summaryCard}
        {/* 상장 코인이 수백 개라 목록은 안에서 스크롤한다. 화면 높이에 맞추되 출금과 내역이 함께 들어갈 만큼은 준다. */}
        <div className="grid gap-[18px] min-[981px]:h-[max(680px,calc(100dvh-354px))] min-[981px]:grid-cols-[minmax(0,1fr)_380px] min-[981px]:grid-rows-[minmax(0,1fr)]">
          {assetTable}
          <div className="flex min-h-0 flex-col gap-[18px]">
            <section aria-label="출금" className="panel shrink-0 p-5">
              <h2 className="mb-3.5 text-[17px] leading-[1.2] font-extrabold">
                {selected ? `${selected.coinSymbol} 출금` : "출금"}
              </h2>
              {withdrawForm ?? (
                <p className="py-6 text-center text-sm font-medium text-muted-foreground">출금할 코인이 없습니다.</p>
              )}
            </section>
            {historyPanel}
          </div>
        </div>
      </>
    );
  };

  return (
    <AppShell>
      <main className="mx-auto flex max-w-[1320px] flex-col gap-3 px-3.5 pt-1 pb-4 md:gap-[18px] md:px-6 md:pt-[22px] md:pb-[30px]">
        <h1 className="sr-only">입출금</h1>
        {exchange && (
          <SegmentedControl
            label="거래소"
            tone="brand"
            fullWidth
            size={isNarrow ? "lg" : "default"}
            className={cn("shrink-0 bg-card", !isNarrow && "w-full max-w-[380px] rounded-[20px]")}
            itemClassName={isNarrow ? "px-0" : "h-10 rounded-[15px] px-0 text-[15px] tracking-[-0.02em]"}
            items={exchanges.map(({ key, name }) => ({ value: key, label: name }))}
            value={exchange.key}
            onChange={(key) => setSearchParams({ exchange: key })}
          />
        )}
        {renderContent()}
      </main>
    </AppShell>
  );
}
