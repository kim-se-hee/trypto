import { cn } from "@/lib/utils";

interface LogoProps {
  className?: string;
}

export function Logo({ className }: LogoProps) {
  return (
    <span className={cn("flex items-center gap-[9px]", className)}>
      <img src="/favicon.svg" alt="" className="size-8" />
      <span className="text-[22px] font-extrabold tracking-[-0.03em]">trypto</span>
    </span>
  );
}
