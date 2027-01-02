import type { ReactNode } from "react";
import bandagedPlane from "@/assets/images/bandaged-plane.webp";
import { formatCurrency, roundToDisplay } from "@/lib/formatters";
import type { RegretSummary } from "@/lib/types/regret";

interface RegretHeroProps {
  summary: RegretSummary;
  /** 좁은 화면. 한 줄로 알려 주는 말만 남긴다. */
  compact?: boolean;
}

const won = (value: number) => formatCurrency(Math.abs(value), "KRW");

/** 원칙을 어겨서 얼마를 잃었는지 한마디로 알려 준다. 어긴 쪽이 이득이었던 경우도 있다. */
export function RegretHero({ summary, compact = false }: RegretHeroProps) {
  const loss = roundToDisplay(summary.totalViolationLoss, "KRW");
  const headline = <Headline loss={loss} violationCount={summary.totalViolations} compact={compact} />;

  if (compact) {
    return (
      <section aria-label="투자 복기 요약" className="panel px-[18px] pt-5 pb-[18px]">
        <h2 className="font-display text-[clamp(24px,7.2vw,28px)] leading-[1.36] tracking-[-0.025em]">{headline}</h2>
      </section>
    );
  }

  const chips: { label: string; value: ReactNode }[] = [
    {
      label: loss < 0 ? "위반 수익" : "위반 손실",
      value: <span className={loss > 0 ? "text-negative" : loss < 0 ? "text-positive" : undefined}>{won(loss)}</span>,
    },
    { label: "실제 자산", value: won(summary.actualAsset) },
    { label: "규칙 준수 시", value: won(summary.ruleFollowedAsset) },
    { label: "위반", value: `${summary.totalViolations.toLocaleString("ko-KR")}건` },
  ];

  return (
    <section
      aria-labelledby="regret-headline"
      className="relative mt-1 flex flex-col justify-center rounded-[30px] border border-b-4 border-outline-border bg-[linear-gradient(105deg,var(--primary-soft)_0%,var(--accent)_62%)] px-9 py-[30px] min-[981px]:min-h-[306px]"
    >
      <p className="text-base leading-normal font-bold text-muted-foreground">투자 복기</p>
      <h2
        id="regret-headline"
        className="mt-1 mb-5 font-display text-[clamp(30px,3.3vw,46px)] leading-[1.32] tracking-[-0.025em]"
      >
        {headline}
      </h2>
      <dl className="flex flex-wrap gap-2.5">
        {chips.map(({ label, value }) => (
          <div key={label} className="rounded-[18px] border border-border bg-card px-[18px] pt-[11px] pb-3">
            <dt className="text-[12.5px] leading-normal font-semibold text-muted-foreground">{label}</dt>
            <dd className="text-[19px] leading-normal font-bold tracking-[-0.01em] whitespace-nowrap">{value}</dd>
          </div>
        ))}
      </dl>
      <img
        src={bandagedPlane}
        alt=""
        width={268}
        height={262}
        className="pointer-events-none absolute right-11 bottom-0 h-[262px] w-[268px] object-contain max-[980px]:hidden"
      />
    </section>
  );
}

interface HeadlineProps {
  loss: number;
  violationCount: number;
  compact: boolean;
}

function Headline({ loss, violationCount, compact }: HeadlineProps) {
  if (violationCount === 0) return "원칙을 어긴 거래가 없습니다.";
  if (loss === 0) {
    return (
      <>
        원칙을 어겼지만
        <br />
        잃은 돈은 없습니다.
      </>
    );
  }

  const [before, after] =
    loss > 0 ? ["원칙만 지켰다면", "더 벌었습니다."] : ["원칙을 어긴 게 오히려", "이득이었습니다."];

  return (
    <>
      {before}
      <br />
      <span className="marker-underline whitespace-nowrap text-link">{won(loss)}</span>
      {compact ? <br /> : " "}
      {after}
    </>
  );
}
