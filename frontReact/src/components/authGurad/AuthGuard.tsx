import { useEffect } from 'react';
import useAuth from './useAuth';
import { Navigate, useLocation } from 'react-router-dom';
import PropTypes from 'prop-types';
import Loader from '../../layouts/loader/Loader';
import { isValidToken } from '../jwt/Jwt';
import {
  clearSessionAndRedirectToLogin,
  getJwtExpMs,
} from '../../utils/sessionAuth';

const AuthGuard = ({ children }: { children: React.ReactNode }) => {
  const auth = useAuth();
  const location = useLocation();

  // Sin token válido o JWT vencido → limpiar y ir a login
  useEffect(() => {
    if (!auth.isInitialized) return;

    const token = localStorage.getItem('accessToken');
    if (!token || !isValidToken(token)) {
      if (auth.isAuthenticated || token) {
        clearSessionAndRedirectToLogin(token ? 'token-invalid' : 'no-token');
      }
      return;
    }

    const expMs = getJwtExpMs(token);
    if (!expMs) return;

    const msLeft = expMs - Date.now();
    if (msLeft <= 0) {
      clearSessionAndRedirectToLogin('token-expired');
      return;
    }

    const timer = window.setTimeout(() => {
      clearSessionAndRedirectToLogin('token-expired');
    }, msLeft);

    return () => window.clearTimeout(timer);
  }, [auth.isInitialized, auth.isAuthenticated, location.pathname]);

  // Al volver a la pestaña: si el token ya no vale → login
  useEffect(() => {
    const onVisible = () => {
      if (document.visibilityState !== 'visible') return;
      if (!auth.isAuthenticated) return;
      const token = localStorage.getItem('accessToken');
      if (!token || !isValidToken(token)) {
        clearSessionAndRedirectToLogin('token-invalid-on-focus');
      }
    };
    document.addEventListener('visibilitychange', onVisible);
    return () => document.removeEventListener('visibilitychange', onVisible);
  }, [auth.isAuthenticated]);

  if (!auth.isInitialized) {
    return <Loader />;
  }

  const token = localStorage.getItem('accessToken');
  const tokenOk = !!(token && isValidToken(token));

  if (!auth.isAuthenticated || !tokenOk) {
    return <Navigate to="/auth/login" state={{ from: location }} replace />;
  }

  return <>{children}</>;
};

AuthGuard.propTypes = {
  children: PropTypes.node,
};

export default AuthGuard;
