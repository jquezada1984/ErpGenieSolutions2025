import React from 'react';
import BrandMark from './BrandMark';

/** Logo en pantallas de auth (fondo claro). */
const AuthLogo = () => {
  return (
    <div className="p-4 d-flex justify-content-center">
      <BrandMark wordmark height={44} />
    </div>
  );
};

export default AuthLogo;
