/**
 * Cierre de sesión forzado y redirección a login cuando no hay sesión válida.
 * Usado por AuthGuard, Apollo, axios y timer de expiración JWT.
 */

const LOGIN_PATH = '/auth/login';

let redirecting = false;

export function clearSessionAndRedirectToLogin(reason?: string): void {
  if (typeof window === 'undefined') return;
  if (window.location.pathname.startsWith('/auth/')) return;
  if (redirecting) return;
  redirecting = true;

  try {
    localStorage.removeItem('accessToken');
    sessionStorage.removeItem('erp.id_empresa');
  } catch {
    /* ignore */
  }

  try {
    window.dispatchEvent(
      new CustomEvent('erp:session-expired', { detail: { reason: reason || 'expired' } })
    );
  } catch {
    /* ignore */
  }

  const from = `${window.location.pathname}${window.location.search}`;
  const q = from && from !== '/' ? `?from=${encodeURIComponent(from)}` : '';
  window.location.replace(`${LOGIN_PATH}${q}`);
}

export function isHttpUnauthorized(status: unknown): boolean {
  return status === 401 || status === 403;
}

/** Errores GraphQL / red que indican sesión inválida. */
export function isGraphqlAuthFailure(graphQLErrors?: readonly { extensions?: { code?: string }; message?: string }[], networkError?: unknown): boolean {
  if (graphQLErrors?.some((e) => {
    const code = String(e.extensions?.code || '').toUpperCase();
    if (code === 'UNAUTHENTICATED' || code === 'FORBIDDEN') return true;
    const msg = String(e.message || '').toLowerCase();
    return msg.includes('unauthorized') || msg.includes('jwt') || msg.includes('token');
  })) {
    return true;
  }
  const net = networkError as { statusCode?: number; status?: number; result?: { errors?: unknown } } | null;
  if (net && isHttpUnauthorized(net.statusCode ?? net.status)) return true;
  return false;
}

export function getJwtExpMs(token: string | null): number | null {
  if (!token) return null;
  try {
    const parts = token.split('.');
    if (parts.length !== 3) return null;
    const payload = JSON.parse(atob(parts[1].replace(/-/g, '+').replace(/_/g, '/')));
    if (!payload?.exp) return null;
    return Number(payload.exp) * 1000;
  } catch {
    return null;
  }
}

/** Adjunta interceptor 401/403 → login a cualquier instancia axios.create(). */
export function attachUnauthorizedInterceptor(client: {
  interceptors: {
    response: {
      use: (
        onFulfilled: (value: unknown) => unknown,
        onRejected: (error: unknown) => unknown
      ) => number;
    };
  };
}): void {
  client.interceptors.response.use(
    (response) => response,
    (error: unknown) => {
      const status = (error as { response?: { status?: number } })?.response?.status;
      if (isHttpUnauthorized(status)) {
        clearSessionAndRedirectToLogin('http-unauthorized');
      }
      return Promise.reject(error);
    }
  );
}
