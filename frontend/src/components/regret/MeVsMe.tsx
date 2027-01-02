import type { ReactNode } from "react";
import { ProfitText } from "@/components/portfolio/ProfitText";
import { ProfitRateText } from "@/components/ranking/ProfitRateText";
import { Switch } from "@/components/ui/switch";
import { formatProfit, roundToDisplay } from "@/lib/formatters";
import { RULE_LABELS, RULE_VIOLATIONS, type RuleImpact } from "@/lib/types/regret";
import type { RuleType } from "@/lib/types/round";
import { cn } from "@/lib/utils";

interface MeVsMeProps {
  rules: RuleImpact[];
  enabledRules: ReadonlySet<RuleType>;
  onToggleRule: (ruleType: RuleType) => void;
  /** 계산할 기록이 모자라면 null */
  btcHoldRate: number | null;
  btcHoldEnabled: boolean;
  onToggleBtcHold: () => void;
}

/** 원칙마다 어겨서 잃은 돈을 적고, 그래프에 넣을지 뺄지 고르게 한다. */
export function MeVsMe({
  rules,
  enabledRules,
  onToggleRule,
  btcHoldRate,
  btcHoldEnabled,
  onToggleBtcHold,
}: MeVsMeProps) {
  return (
    <section
      aria-labelledby="me-vs-me"
      className="panel min-w-0 self-start px-[18px] pt-[18px] pb-1 md:px-[26px] md:pt-6 md:pb-1.5"
    >
      <h2 id="me-vs-me" className="font-display text-xl leading-[1.3] md:text-[22px]">
        나 vs 나
      </h2>
      <p className="mt-[3px] mb-3.5 text-[13px] leading-normal font-medium text-muted-foreground md:mb-4 md:text-sm">
        {describe(rules)}
      </p>
      <ul>
        {rules.map(({ ruleType, thresholdValue, violationCount, totalLossAmount }) => (
          <ToggleRow
            key={ruleType}
            name={RULE_LABELS[ruleType]}
            description={RULE_VIOLATIONS[ruleType](thresholdValue, violationCount)}
            isOn={enabledRules.has(ruleType)}
            onToggle={() => onToggleRule(ruleType)}
          >
            <ProfitText value={-totalLossAmount} baseCurrency="KRW">
              {formatProfit(-totalLossAmount, "KRW")}
            </ProfitText>
          </ToggleRow>
        ))}
        <ToggleRow
          name="BTC만 홀드한 나"
          description="BTC만 사서 한 번도 안 팔았을 때 수익률"
          isOn={btcHoldEnabled}
          onToggle={onToggleBtcHold}
          isBenchmark
        >
          {btcHoldRate !== null && <ProfitRateText percent={btcHoldRate} />}
        </ToggleRow>
      </ul>
    </section>
  );
}

function describe(rules: RuleImpact[]): string {
  if (rules.length === 0) return "설정한 투자 원칙이 없습니다.";
  const hasGain = rules.some(({ totalLossAmount }) => roundToDisplay(totalLossAmount, "KRW") < 0);
  return `원칙을 어겨서 ${hasGain ? "잃거나 번" : "잃은"} 돈입니다. 끄고 켜면 위 그래프가 바뀝니다.`;
}

interface ToggleRowProps {
  name: string;
  description: string;
  isOn: boolean;
  onToggle: () => void;
  /** 내 원칙이 아니라 견주어 보는 기준. 위에 굵은 줄을 긋고 스위치 색을 달리한다. */
  isBenchmark?: boolean;
  /** 오른쪽에 적는 금액이나 수익률 */
  children: ReactNode;
}

function ToggleRow({ name, description, isOn, onToggle, isBenchmark = false, children }: ToggleRowProps) {
  const dimmed = cn("transition-opacity", !isOn && "opacity-50");

  return (
    <li
      className={cn(
        "grid grid-cols-[46px_minmax(0,1fr)_auto] items-center gap-x-3 gap-y-0.5 border-t border-divider py-[15px] md:gap-x-4 md:py-5",
        isBenchmark && "border-t-2 border-input",
      )}
    >
      <label className="contents cursor-pointer">
        <Switch
          checked={isOn}
          onCheckedChange={onToggle}
          tone={isBenchmark ? "muted" : "primary"}
          className="row-span-2"
        />
        <span className={cn("text-[15.5px] leading-[1.35] font-bold md:text-[17px]", dimmed)}>{name}</span>
        <span
          className={cn(
            "col-start-3 font-display text-[clamp(16px,4.9vw,19px)] leading-[1.35] tracking-[-0.01em] whitespace-nowrap md:row-span-2 md:row-start-1 md:text-[22px]",
            dimmed,
          )}
        >
          {children}
        </span>
        <span
          className={cn(
            "col-start-2 text-[13px] leading-[1.4] font-medium text-muted-foreground max-md:col-span-2 md:row-start-2 md:text-sm",
            dimmed,
          )}
        >
          {description}
        </span>
      </label>
    </li>
  );
}
