import { SocialLoginButtons } from "@/components/auth/SocialLoginButtons";
import { Logo } from "@/components/layout/Logo";

export function LoginPage() {
  return (
    <div className="flex min-h-dvh items-center justify-center bg-background bg-page px-4">
      <div className="w-full max-w-[380px] animate-enter">
        {/* Logo */}
        <div className="mb-10 text-center">
          <Logo className="justify-center" />
          <p className="mt-3 text-sm text-muted-foreground">
            기록으로 배우는 코인 모의투자
          </p>
        </div>

        {/* Login card */}
        <div className="rounded-3xl border border-b-4 border-border border-b-card-edge bg-card p-6">
          <SocialLoginButtons />
        </div>
      </div>
    </div>
  );
}
