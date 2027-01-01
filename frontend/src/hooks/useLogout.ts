import { useCallback } from "react";
import { useNavigate } from "react-router-dom";
import { useAuth } from "@/contexts/AuthContext";

/**
 * 로그아웃하고 랜딩으로 보낸다. 먼저 공개 라우트(/)로 옮긴 뒤 세션을 비운다 — 순서를 바꾸면
 * user 가 비는 순간 보호 라우트가 /login 으로 리다이렉트해 이 이동을 덮어쓴다.
 */
export function useLogout(): () => Promise<void> {
  const { logout } = useAuth();
  const navigate = useNavigate();

  return useCallback(async () => {
    navigate("/", { replace: true });
    await logout();
  }, [logout, navigate]);
}
