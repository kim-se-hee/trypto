import * as React from "react"
import { cva, type VariantProps } from "class-variance-authority"
import { Slot } from "radix-ui"

import { cn } from "@/lib/utils"

const buttonVariants = cva(
  "pressable inline-flex items-center justify-center gap-2 whitespace-nowrap disabled:pointer-events-none disabled:opacity-[.42] [&_svg]:pointer-events-none [&_svg:not([class*='size-'])]:size-4 shrink-0 [&_svg]:shrink-0 outline-none focus-visible:ring-ring focus-visible:ring-[3px] focus-visible:ring-offset-2 focus-visible:ring-offset-background aria-invalid:ring-destructive/20 dark:aria-invalid:ring-destructive/40 aria-invalid:border-destructive",
  {
    variants: {
      variant: {
        default:
          "font-display pb-[3px] bg-primary text-primary-foreground shadow-[inset_0_-4px_0_var(--primary-edge)]",
        destructive:
          "font-display pb-[3px] bg-destructive text-destructive-foreground shadow-[inset_0_-4px_0_var(--destructive-edge)]",
        highlight:
          "font-display pb-[3px] bg-highlight text-highlight-foreground shadow-[inset_0_-4px_0_var(--highlight-edge)]",
        outline:
          "font-display pb-[3px] border-2 border-outline-border bg-card text-link shadow-[inset_0_-4px_0_var(--card-edge)]",
        secondary: "font-bold bg-primary-soft text-primary-soft-foreground",
        ghost: "font-bold text-muted-foreground hover:text-foreground",
        link: "font-bold text-link underline-offset-4 hover:underline",
      },
      size: {
        default: "h-[46px] rounded-[15px] px-6 text-base has-[>svg]:px-5",
        xs: "h-7 gap-1 rounded-[10px] px-2.5 text-xs [&_svg:not([class*='size-'])]:size-3",
        sm: "h-10 gap-1.5 rounded-[14px] px-[18px] text-[15px] has-[>svg]:px-3.5",
        lg: "h-14 rounded-2xl px-6 text-[19px] has-[>svg]:px-5",
        icon: "size-10 rounded-[14px]",
        "icon-xs": "size-7 rounded-[10px] [&_svg:not([class*='size-'])]:size-3",
        "icon-sm": "size-9 rounded-xl",
        "icon-lg": "size-11 rounded-[14px]",
      },
    },
    defaultVariants: {
      variant: "default",
      size: "default",
    },
  }
)

function Button({
  className,
  variant = "default",
  size = "default",
  asChild = false,
  ...props
}: React.ComponentProps<"button"> &
  VariantProps<typeof buttonVariants> & {
    asChild?: boolean
  }) {
  const Comp = asChild ? Slot.Root : "button"

  return (
    <Comp
      data-slot="button"
      data-variant={variant}
      data-size={size}
      className={cn(buttonVariants({ variant, size, className }))}
      {...props}
    />
  )
}

export { Button }
