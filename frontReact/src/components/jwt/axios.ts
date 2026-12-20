import axios from 'axios';
import { clearSessionAndRedirectToLogin, isHttpUnauthorized } from '../../utils/sessionAuth';

const instance = axios.create({
  baseURL: import.meta.env.VITE_API_URL || 'http://localhost:3001',
  timeout: 10000,
});

instance.interceptors.response.use(
  (response) => response,
  (error) => {
    if (isHttpUnauthorized(error.response?.status)) {
      clearSessionAndRedirectToLogin('http-unauthorized');
    }
    return Promise.reject(error);
  }
);

export default instance;
