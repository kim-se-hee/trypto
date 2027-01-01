import * as React from "react"

import { cn } from "@/lib/utils"

function Input({ className, type, ...props }: React.ComponentProps<"input">) {
  return (
    <input
      type={type}
      data-slot="input"
      className={cn(
        "file:text-foreground placeholder:text-subtle-foreground selection:bg-primary selection:text-primary-foreground border-input h-[52px] w-full min-w-0 rounded-[17px] border bg-muted px-4 py-1 text-base font-semibold transition-colors placeholder:font-medium outline-none file:inline-flex file:h-7 file:border-0 file:bg-transparent file:text-sm file:font-medium disabled:pointer-events-none disabled:cursor-not-allowed disabled:opacity-50",
        "focus-visible:border-ring",
        "aria-invalid:border-negative",
        className
      )}
      {...props}
    />
  )
}

export { Input }
