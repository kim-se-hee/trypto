import { useNavigate } from "react-router-dom";
import { Button } from "@/components/ui/button";

/** 라운드가 없을 때 주문 칸이 있던 자리에 놓는 안내. */
export function NoRoundPrompt() {
  const navigate = useNavigate();

  return (
    <>
      <h2 className="text-[19px] leading-[1.4] font-extrabold tracking-[-0.02em]">진행 중인 라운드가 없습니다</h2>
      <p className="mt-1 mb-4 text-[14.5px] leading-[1.6] font-medium text-muted-foreground">
        라운드를 시작하면 주문할 수 있습니다.
      </p>
      <Button size="lg" className="w-full" onClick={() => navigate("/round/new")}>
        새 라운드 시작
      </Button>
    </>
  );
}
