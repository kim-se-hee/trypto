import { useId } from "react";
import { cn } from "@/lib/utils";

interface Plane {
  sky: string;
  wing: string;
  fold: string;
  /** 날개 무늬의 모양과 색 */
  pattern: "stripe" | "dot";
  ink: string;
}

const MY_PLANE: Plane = { sky: "#2BCBD2", wing: "#FFFFFF", fold: "#BDEDEF", pattern: "stripe", ink: "#FFCB38" };

// 앱의 user_avatar.dart 와 순서까지 같아야 같은 사람이 웹과 앱에서 같은 그림으로 보인다.
const PLANES: Plane[] = [
  { sky: "#FFCB38", wing: "#7A4BE0", fold: "#5930B4", pattern: "dot", ink: "#FFFFFF" },
  { sky: "#7A4BE0", wing: "#FFFFFF", fold: "#D5C4FB", pattern: "dot", ink: "#2BCBD2" },
  { sky: "#D5C4FB", wing: "#7A4BE0", fold: "#5930B4", pattern: "stripe", ink: "#FFCB38" },
  { sky: "#BFF0F1", wing: "#129CA3", fold: "#0B7077", pattern: "stripe", ink: "#DCF8F8" },
  { sky: "#FFE7A3", wing: "#2BCBD2", fold: "#129CA3", pattern: "dot", ink: "#FFFFFF" },
  { sky: "#FFD1E3", wing: "#FFFFFF", fold: "#F3A9C7", pattern: "stripe", ink: "#7A4BE0" },
];

const DOTS = [[32, 56], [49, 55], [66, 51], [57, 42], [74, 40], [83, 34], [40, 62]];

interface UserAvatarProps {
  /** 다른 사람의 그림을 그릴 때 준다. 비우면 내 그림이다. */
  userId?: number;
  className?: string;
}

/** 프로필 그림. 무늬 날개를 단 종이비행기다. 크기는 className 으로 정한다. */
export function UserAvatar({ userId, className }: UserAvatarProps) {
  const wingId = useId();
  const plane = userId === undefined ? MY_PLANE : PLANES[userId % PLANES.length];

  return (
    <svg viewBox="0 0 120 120" aria-hidden="true" className={cn("size-9 shrink-0", className)}>
      <clipPath id={wingId}>
        <polygon points="98,30 14,59 51,64" />
      </clipPath>
      <circle cx="60" cy="60" r="60" fill={plane.sky} />
      <g strokeWidth="7" strokeLinejoin="round">
        <polygon points="98,30 51,64 58,94" fill={plane.fold} stroke={plane.fold} />
        <polygon points="98,30 14,59 51,64" fill={plane.wing} stroke={plane.wing} />
      </g>
      <g clipPath={`url(#${wingId})`}>
        {plane.pattern === "stripe" ? (
          <path d="M42 20L20 80M62 20L40 80M82 20L60 80" stroke={plane.ink} strokeWidth="7" />
        ) : (
          DOTS.map(([cx, cy]) => <circle key={`${cx}-${cy}`} cx={cx} cy={cy} r="5" fill={plane.ink} />)
        )}
      </g>
    </svg>
  );
}
