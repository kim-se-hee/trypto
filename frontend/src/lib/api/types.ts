export interface ApiResponseDto<T> {
  status: number;
  code: string;
  message: string;
  data: T;
}

export interface CursorPageResponseDto<T> {
  content: T[];
  nextCursor: number | null;
  hasNext: boolean;
}

export type QueryPrimitive = string | number | boolean | null | undefined;
export type QueryParams = Record<string, QueryPrimitive>;

export interface ApiRequestOptions extends Omit<RequestInit, "body"> {
  body?: unknown;
  query?: QueryParams;
}

export class ApiClientError extends Error {
  readonly status: number;
  readonly code: string;
  readonly data: unknown;

  constructor(message: string, status: number, code: string, data?: unknown) {
    super(message);
    this.name = "ApiClientError";
    this.status = status;
    this.code = code;
    this.data = data;
  }
}

export function isApiClientError(error: unknown): error is ApiClientError {
  return error instanceof ApiClientError;
}

/** 화면에 그대로 보여 줄 오류 문구. 서버가 보낸 문구가 있으면 그것을 쓴다. */
export function toReadableError(error: unknown): string {
  if (isApiClientError(error)) {
    return error.message || error.code;
  }
  return "요청을 처리하지 못했습니다. 잠시 후 다시 시도해 주세요.";
}
