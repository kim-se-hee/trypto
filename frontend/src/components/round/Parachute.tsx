import parachuteDark from "@/assets/images/parachute-dark.webp";
import parachuteLight from "@/assets/images/parachute-light.webp";
import { cn } from "@/lib/utils";

/** 낙하산을 탄 코인. 어두운 바탕에서는 줄이 묻히지 않게 밝은 그림을 쓴다. */
export function Parachute({ className }: { className?: string }) {
  return (
    <>
      <img src={parachuteLight} alt="" className={cn("object-contain dark:hidden", className)} />
      <img src={parachuteDark} alt="" className={cn("hidden object-contain dark:block", className)} />
    </>
  );
}
