import { EXCHANGES } from "@/lib/types/coins";
import { apiGet } from "./client";
import { toFrontRuleType, type BackendRuleType } from "./mappers";
import type {
  AssetSnapshot,
  EmergencyCharge,
  RegretSummary,
  RuleImpact,
  ViolationTrade,
} from "@/lib/types/regret";

// ── 백엔드 응답 타입 ──────────────────────────────────

interface BackendRuleImpact {
  ruleType: BackendRuleType;
  violationCount: number;
  thresholdValue: number;
  totalLossAmount: number;
}

interface BackendRealization {
  realizedOn: string;
  lossAmountKrw: number;
}

interface BackendViolatedRule {
  ruleType: BackendRuleType;
  lossAmount: number;
  lossAmountKrw: number;
  unrealizedLossAmountKrw: number;
  realizations: BackendRealization[];
}

interface BackendViolationDetail {
  violationDetailId: number;
  orderId: number | null;
  exchangeId: number;
  exchangeName: string;
  currency: string;
  coinSymbol: string;
  violatedRules: BackendViolatedRule[];
  totalLossAmount: number;
  totalLossAmountKrw: number;
  occurredAt: string;
}

interface BackendRegretReportResponse {
  roundId: number;
  /** 아직 집계한 적이 없으면 null */
  analysisStart: string | null;
  totalViolationLoss: number;
  actualAsset: number;
  ruleFollowedAsset: number;
  totalViolations: number;
  ruleImpacts: BackendRuleImpact[];
  violationDetails: BackendViolationDetail[];
}

interface BackendAssetHistoryItem {
  snapshotDate: string;
  actualAsset: number;
  ruleFollowedAsset: number;
  btcHoldAsset: number;
}

interface BackendRegretChartResponse {
  roundId: number;
  totalDays: number;
  assetHistory: BackendAssetHistoryItem[];
  violationMarkers: Array<{
    snapshotDate: string;
    assetValue: number;
  }>;
  emergencyCharges: Array<{
    chargedDate: string;
    amount: number;
  }>;
}

// ── 프론트 변환 결과 타입 ──────────────────────────────

export interface RegretReportData {
  /** 밤마다 도는 집계가 이 라운드를 한 번이라도 다뤘는지. 아니면 금액이 모두 0 으로 온다. */
  isAggregated: boolean;
  summary: RegretSummary;
  rules: RuleImpact[];
  violationTrades: ViolationTrade[];
}

export interface RegretChartData {
  snapshots: AssetSnapshot[];
  btcHoldValues: number[];
  /** 원칙을 어긴 날. yyyy-MM-dd */
  violationDates: string[];
  /** 원칙 골라 보기가 배수를 다시 굴릴 때 필요하다. */
  emergencyCharges: EmergencyCharge[];
}

// ── API 호출 + 변환 ──────────────────────────────────

export async function getRegretReport(
  roundId: number,
  userId: number,
): Promise<RegretReportData> {
  const data = await apiGet<BackendRegretReportResponse>(
    `/api/rounds/${roundId}/regret`,
    { userId },
  );

  const summary: RegretSummary = {
    totalViolationLoss: Number(data.totalViolationLoss),
    actualAsset: Number(data.actualAsset),
    ruleFollowedAsset: Number(data.ruleFollowedAsset),
    totalViolations: data.totalViolations,
  };

  const rules: RuleImpact[] = data.ruleImpacts.map((impact) => ({
    ruleType: toFrontRuleType(impact.ruleType),
    thresholdValue: Number(impact.thresholdValue),
    violationCount: impact.violationCount,
    totalLossAmount: Number(impact.totalLossAmount),
  }));

  const violationTrades: ViolationTrade[] = data.violationDetails.map((detail) => ({
    id: detail.violationDetailId,
    coinSymbol: detail.coinSymbol,
    occurredAt: detail.occurredAt,
    exchangeId: detail.exchangeId,
    exchangeName: EXCHANGES.find(({ id }) => id === detail.exchangeId)?.name ?? detail.exchangeName,
    currency: detail.currency,
    violatedRules: detail.violatedRules.map((rule) => ({
      ruleType: toFrontRuleType(rule.ruleType),
      lossAmount: Number(rule.lossAmount),
      lossAmountKrw: Number(rule.lossAmountKrw),
      unrealizedLossAmountKrw: Number(rule.unrealizedLossAmountKrw),
      realizations: (rule.realizations ?? []).map((realization) => ({
        realizedOn: realization.realizedOn,
        lossAmountKrw: Number(realization.lossAmountKrw),
      })),
    })),
    totalLossAmount: Number(detail.totalLossAmount),
    totalLossAmountKrw: Number(detail.totalLossAmountKrw),
  }));

  return { isAggregated: data.analysisStart !== null, summary, rules, violationTrades };
}

export async function getRegretChart(
  roundId: number,
  userId: number,
): Promise<RegretChartData> {
  const data = await apiGet<BackendRegretChartResponse>(
    `/api/rounds/${roundId}/regret/chart`,
    { userId },
  );

  // 서버가 주는 총 일수는 첫 스냅샷과 마지막 스냅샷의 날짜 차이다. 스냅샷이 빠진 날이 있으면
  // 개수와 달라지므로, 라벨 간격을 정하는 기준은 서버 값을 그대로 쓴다.
  const snapshots: AssetSnapshot[] = data.assetHistory.map((item) => ({
    date: item.snapshotDate,
    actual: Number(item.actualAsset),
    ruleFollowed: Number(item.ruleFollowedAsset),
  }));

  const btcHoldValues = data.assetHistory.map((item) => Number(item.btcHoldAsset));

  const violationDates = (data.violationMarkers ?? []).map((marker) => marker.snapshotDate);

  const emergencyCharges: EmergencyCharge[] = (data.emergencyCharges ?? []).map((charge) => ({
    chargedDate: charge.chargedDate,
    amount: Number(charge.amount),
  }));

  return { snapshots, btcHoldValues, violationDates, emergencyCharges };
}
