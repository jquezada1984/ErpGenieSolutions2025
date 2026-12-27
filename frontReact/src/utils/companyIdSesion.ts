/**
 * Empresa efectiva para headers X-Company-Id.
 * EMPRESA: id_empresa del JWT.
 * GLOBAL: empresa elegida en sesión (erp.id_empresa), con fallback legado y JWT.
 */
export function companyIdDesdeSesion(token: string | null): string {
  let fromJwt = '';
  let scope = 'EMPRESA';
  if (token) {
    try {
      const payload = JSON.parse(atob(token.split('.')[1]));
      fromJwt = payload.id_empresa || '';
      scope = String(payload.scope_acceso || 'EMPRESA').trim().toUpperCase();
    } catch {
      /* ignore */
    }
  }
  if (scope !== 'GLOBAL') return fromJwt;
  try {
    const stored =
      sessionStorage.getItem('erp.id_empresa') ||
      sessionStorage.getItem('configuracion.id_empresa') ||
      '';
    return stored || fromJwt;
  } catch {
    return fromJwt;
  }
}

export function userIdDesdeToken(token: string | null): string {
  if (!token) return '';
  try {
    const payload = JSON.parse(atob(token.split('.')[1]));
    return String(payload.sub || payload.id || payload.id_usuario || '');
  } catch {
    return '';
  }
}

type HeaderBag = {
  Authorization?: string;
  [key: string]: unknown;
};

/** Aplica JWT + X-Company-Id / X-User-Id según scope. */
export function applySessionHeaders(config: { headers?: HeaderBag }): void {
  if (!config.headers) config.headers = {};
  const token = typeof localStorage !== 'undefined' ? localStorage.getItem('accessToken') : null;
  if (!token) return;
  config.headers.Authorization = `Bearer ${token}`;
  const companyId = companyIdDesdeSesion(token);
  if (companyId) config.headers['X-Company-Id'] = companyId;
  const userId = userIdDesdeToken(token);
  if (userId) config.headers['X-User-Id'] = userId;
  try {
    const payload = JSON.parse(atob(token.split('.')[1]));
    if (payload.scope_acceso) {
      config.headers['X-Scope-Acceso'] = String(payload.scope_acceso);
    }
  } catch {
    /* ignore */
  }
}
