import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";

interface NoticePanelProps {
  title: string;
  description: string;
  actionLabel: string;
  onAction: () => void;
  className?: string;
}

/** 보여 줄 것이 없는 자리에 놓는 판. 왜 비었는지와 다음에 할 일을 적는다. */
export function NoticePanel({ title, description, actionLabel, onAction, className }: NoticePanelProps) {
  return (
    <section
      className={cn("panel flex flex-col items-center justify-center px-5 pt-[52px] pb-14 text-center", className)}
    >
      <h2 className="text-lg font-extrabold tracking-[-0.02em] md:text-xl">{title}</h2>
      <p className="mt-1.5 mb-5 text-sm font-medium text-muted-foreground md:text-[15px]">{description}</p>
      <Button className="h-[52px] w-[200px] rounded-2xl text-lg" onClick={onAction}>
        {actionLabel}
      </Button>
    </section>
  );
}
