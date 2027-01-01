import { useId } from "react";
import { cn } from "@/lib/utils";

interface UserAvatarProps {
  className?: string;
}

/** 프로필 그림. 줄무늬 날개를 단 종이비행기다. 크기는 className 으로 정한다. */
export function UserAvatar({ className }: UserAvatarProps) {
  const wingId = useId();
  return (
    <svg viewBox="0 0 120 120" aria-hidden="true" className={cn("size-9 shrink-0", className)}>
      <clipPath id={wingId}>
        <polygon points="98,30 14,59 51,64" />
      </clipPath>
      <circle cx="60" cy="60" r="60" fill="#2BCBD2" />
      <polygon points="98,30 51,64 58,94" fill="#BDEDEF" stroke="#BDEDEF" strokeWidth="7" strokeLinejoin="round" />
      <polygon points="98,30 14,59 51,64" fill="#FFFFFF" stroke="#FFFFFF" strokeWidth="7" strokeLinejoin="round" />
      <g clipPath={`url(#${wingId})`} stroke="#FFCB38" strokeWidth="7">
        <path d="M42 20L20 80" />
        <path d="M62 20L40 80" />
        <path d="M82 20L60 80" />
      </g>
    </svg>
  );
}
