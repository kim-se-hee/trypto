import { useState, useCallback, useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { AppShell } from "@/components/layout/AppShell";
import { FeedbackCard } from "@/components/feedback/FeedbackCard";
import { NoRoundNotice } from "@/components/round/NoRoundNotice";
import { useAuth } from "@/contexts/AuthContext";
import { useRound } from "@/contexts/RoundContext";
import { useLogout } from "@/hooks/useLogout";
import { changeNickname, getUserProfile } from "@/lib/api/user-api";
import { endRound } from "@/lib/api/round-api";
import { formatKRW } from "@/lib/formatters";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { Separator } from "@/components/ui/separator";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import type { RuleType } from "@/lib/types/round";

const RULE_LABEL: Record<RuleType, { label: string; unit: string }> = {
  STOP_LOSS: { label: "손절", unit: "%" },
  TAKE_PROFIT: { label: "익절", unit: "%" },
  NO_CHASE_BUY: { label: "추격 매수 금지", unit: "%" },
  AVERAGING_LIMIT: { label: "물타기 제한", unit: "회" },
  OVERTRADE_LIMIT: { label: "과매매 제한", unit: "회/일" },
};

const STATUS_VARIANT: Record<string, "default" | "secondary" | "destructive" | "outline"> = {
  ACTIVE: "default",
  BANKRUPT: "destructive",
  ENDED: "secondary",
};

const STATUS_LABEL: Record<string, string> = {
  ACTIVE: "진행중",
  BANKRUPT: "파산",
  ENDED: "종료",
};

function formatExactKRW(value: number): string {
  return value.toLocaleString("ko-KR") + "원";
}

function formatDate(iso: string): string {
  return new Date(iso).toLocaleDateString("ko-KR", {
    year: "numeric",
    month: "long",
    day: "numeric",
  });
}

export function MyPage() {
  const { user, updateUser } = useAuth();
  const { activeRound, clearRound } = useRound();
  const navigate = useNavigate();
  const logout = useLogout();

  const [editingNickname, setEditingNickname] = useState(false);
  const [nicknameInput, setNicknameInput] = useState(user?.nickname ?? "");
  const [endDialogOpen, setEndDialogOpen] = useState(false);
  const [endedDialogOpen, setEndedDialogOpen] = useState(false);
  const [joinedAt, setJoinedAt] = useState<string | null>(null);

  useEffect(() => {
    if (!user) return;
    let cancelled = false;
    getUserProfile()
      .then((profile) => {
        if (!cancelled) setJoinedAt(profile.createdAt);
      })
      .catch((error) => console.error("Failed to load user profile", error));
    return () => {
      cancelled = true;
    };
  }, [user]);

  const handleNicknameSave = useCallback(async () => {
    const trimmed = nicknameInput.trim();
    if (!trimmed || trimmed === user?.nickname || !user) {
      setEditingNickname(false);
      return;
    }
    try {
      await changeNickname(trimmed);
      updateUser({ nickname: trimmed });
    } catch (error) {
      console.error("Failed to change nickname", error);
    }
    setEditingNickname(false);
  }, [nicknameInput, user, updateUser]);

  const handleEndRound = useCallback(async () => {
    if (!activeRound || !user) return;
    try {
      await endRound(activeRound.roundId, user.userId);
      clearRound();
      setEndDialogOpen(false);
      setEndedDialogOpen(true);
    } catch (error) {
      console.error("Failed to end round", error);
    }
  }, [activeRound, user, clearRound]);

  const handleEndedConfirm = useCallback(() => {
    setEndedDialogOpen(false);
    navigate("/market", { replace: true });
  }, [navigate]);

  return (
    <AppShell>

      {/* Page header */}
      <section className="animate-enter border-b border-border/40 pb-5 pt-6 sm:pb-6 sm:pt-8">
        <div className="mx-auto max-w-6xl px-4">
          <h1 className="font-display text-2xl tracking-tight sm:text-3xl">마이페이지</h1>
          <p className="mt-1.5 text-sm text-muted-foreground sm:mt-2">
            프로필 관리 및 투자 라운드 현황
          </p>
        </div>
      </section>

      <main className="mx-auto max-w-6xl px-4 py-6">
        <div className="grid grid-cols-1 items-start gap-6 lg:grid-cols-2">
          {/* 프로필 카드 */}
          <Card>
            <CardHeader>
              <CardTitle className="text-base">프로필</CardTitle>
            </CardHeader>
            <CardContent className="flex flex-col gap-5">
              {/* 닉네임 */}
              <div className="flex items-center justify-between gap-3">
                <span className="text-sm text-muted-foreground">닉네임</span>
                {editingNickname ? (
                  <div className="flex items-center gap-2">
                    <Input
                      value={nicknameInput}
                      onChange={(e) => setNicknameInput(e.target.value)}
                      className="h-10 w-36 rounded-[14px]"
                      onKeyDown={(e) => e.key === "Enter" && handleNicknameSave()}
                      autoFocus
                    />
                    <Button size="sm" onClick={handleNicknameSave}>
                      저장
                    </Button>
                  </div>
                ) : (
                  <div className="flex items-center gap-2">
                    <span className="text-sm font-semibold">{user?.nickname}</span>
                    <Button
                      size="xs"
                      variant="secondary"
                      onClick={() => {
                        setNicknameInput(user?.nickname ?? "");
                        setEditingNickname(true);
                      }}
                    >
                      수정
                    </Button>
                  </div>
                )}
              </div>

              <div className="flex items-center justify-between">
                <span className="text-sm text-muted-foreground">가입일</span>
                <span className="text-sm">{joinedAt ? formatDate(joinedAt) : "-"}</span>
              </div>
            </CardContent>
          </Card>

          {/* 현재 라운드 정보 */}
          <Card>
            <CardHeader>
              <CardTitle className="text-base">현재 라운드</CardTitle>
            </CardHeader>
            <CardContent>
              {activeRound ? (
                <div className="flex flex-col gap-5">
                  {/* 라운드 기본 정보 */}
                  <div className="flex items-center gap-3">
                    <span className="text-lg font-bold">라운드 {activeRound.roundNumber}</span>
                    <Badge variant={STATUS_VARIANT[activeRound.status] ?? "outline"}>
                      {STATUS_LABEL[activeRound.status] ?? activeRound.status}
                    </Badge>
                  </div>
                  <p className="text-xs text-muted-foreground">
                    시작일: {formatDate(activeRound.startedAt)}
                  </p>

                  {/* Stat grid — 좁은 화면에서 원 단위를 다 적으면 칸을 넘겨 두 줄이 된다. 만·억으로 줄여 적는다. */}
                  <div className="grid grid-cols-3 gap-2 sm:gap-3">
                    <div className="rounded-xl bg-secondary/40 p-3 text-center">
                      <p className="text-[11px] text-muted-foreground">시드머니</p>
                      <p className="mt-1 text-sm font-bold">
                        <span className="sm:hidden">{formatKRW(activeRound.initialSeed)}</span>
                        <span className="hidden sm:inline">{formatExactKRW(activeRound.initialSeed)}</span>
                      </p>
                    </div>
                    <div className="rounded-xl bg-secondary/40 p-3 text-center">
                      <p className="text-[11px] text-muted-foreground">긴급자금 상한</p>
                      <p className="mt-1 text-sm font-bold">
                        <span className="sm:hidden">{formatKRW(activeRound.emergencyFundingLimit)}</span>
                        <span className="hidden sm:inline">{formatExactKRW(activeRound.emergencyFundingLimit)}</span>
                      </p>
                    </div>
                    <div className="rounded-xl bg-secondary/40 p-3 text-center">
                      <p className="text-[11px] text-muted-foreground">남은 충전</p>
                      <p className="mt-1 text-sm font-bold">
                        {activeRound.emergencyChargeCount}회
                      </p>
                    </div>
                  </div>

                  <Separator />

                  {/* 투자 원칙 */}
                  <div>
                    <h3 className="mb-2 text-sm font-semibold">투자 원칙</h3>
                    {activeRound.rules.length > 0 ? (
                      <div className="flex flex-col gap-1.5">
                        {activeRound.rules.map((rule) => {
                          const cfg = RULE_LABEL[rule.ruleType];
                          return (
                            <div
                              key={rule.ruleId}
                              className="flex items-center justify-between rounded-lg bg-secondary/30 px-3 py-2"
                            >
                              <span className="text-sm">{cfg.label}</span>
                              <span className="text-sm font-semibold">
                                {rule.thresholdValue}
                                {cfg.unit}
                              </span>
                            </div>
                          );
                        })}
                      </div>
                    ) : (
                      <p className="text-xs text-muted-foreground">설정된 원칙이 없습니다.</p>
                    )}
                  </div>

                  <Separator />

                  {/* 라운드 종료 */}
                  <Dialog open={endDialogOpen} onOpenChange={setEndDialogOpen}>
                    <DialogTrigger asChild>
                      <Button variant="destructive" className="w-full">
                        라운드 종료
                      </Button>
                    </DialogTrigger>
                    <DialogContent showCloseButton={false}>
                      <DialogHeader>
                        <DialogTitle>라운드를 종료하시겠습니까?</DialogTitle>
                        <DialogDescription>
                          종료된 라운드는 복구할 수 없습니다. 현재 보유한 모든 자산과 주문 내역이
                          초기화됩니다.
                        </DialogDescription>
                      </DialogHeader>
                      <DialogFooter>
                        <Button variant="ghost" onClick={() => setEndDialogOpen(false)}>
                          취소
                        </Button>
                        <Button variant="destructive" onClick={handleEndRound}>
                          종료
                        </Button>
                      </DialogFooter>
                    </DialogContent>
                  </Dialog>
                </div>
              ) : (
                <NoRoundNotice />
              )}
            </CardContent>
          </Card>

          {/* 피드백 */}
          <FeedbackCard />
        </div>

        <div className="mt-4 px-1">
          <Button variant="ghost" size="sm" className="px-2 font-semibold" onClick={() => void logout()}>
            로그아웃
          </Button>
        </div>
      </main>

      {/* 라운드 종료 완료 */}
      <Dialog open={endedDialogOpen} onOpenChange={(open) => !open && handleEndedConfirm()}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>수고하셨어요. 한 라운드를 마무리했습니다.</DialogTitle>
            <DialogDescription>
              시세는 계속 둘러보실 수 있어요. 준비되면 새 라운드를 시작해보세요.
            </DialogDescription>
          </DialogHeader>
          <DialogFooter>
            <Button onClick={handleEndedConfirm}>확인</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </AppShell>
  );
}
