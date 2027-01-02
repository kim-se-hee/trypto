import * as React from "react"
import { Switch as SwitchPrimitive } from "radix-ui"

import { cn } from "@/lib/utils"

function Switch({
  className,
  size = "default",
  tone = "primary",
  ...props
}: React.ComponentProps<typeof SwitchPrimitive.Root> & {
  size?: "sm" | "default"
  /** 켰을 때의 색. muted 는 나란히 놓인 다른 스위치와 성격이 다른 것에 쓴다. */
  tone?: "primary" | "muted"
}) {
  return (
    <SwitchPrimitive.Root
      data-slot="switch"
      data-size={size}
      className={cn(
        "peer group/switch inline-flex shrink-0 items-center rounded-full px-1 pb-[3px] transition-colors outline-none focus-visible:ring-[3px] focus-visible:ring-ring focus-visible:ring-offset-2 focus-visible:ring-offset-card disabled:cursor-not-allowed disabled:opacity-50",
        tone === "primary"
          ? "data-[state=checked]:bg-primary data-[state=checked]:shadow-[inset_0_-3px_0_var(--primary-edge)]"
          : "data-[state=checked]:bg-switch-muted data-[state=checked]:shadow-[inset_0_-3px_0_var(--switch-muted-edge)]",
        "data-[state=unchecked]:bg-switch-off data-[state=unchecked]:shadow-[inset_0_-3px_0_var(--switch-off-edge)]",
        "data-[size=default]:h-7 data-[size=default]:w-[46px] data-[size=sm]:h-5 data-[size=sm]:w-8",
        className
      )}
      {...props}
    >
      <SwitchPrimitive.Thumb
        data-slot="switch-thumb"
        className="pointer-events-none block rounded-full bg-white transition-transform group-data-[size=default]/switch:size-5 group-data-[size=sm]/switch:size-3 data-[state=unchecked]:translate-x-0 group-data-[size=default]/switch:data-[state=checked]:translate-x-[18px] group-data-[size=sm]/switch:data-[state=checked]:translate-x-3"
      />
    </SwitchPrimitive.Root>
  )
}

export { Switch }
