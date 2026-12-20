import React from 'react';
import CambioMasivoStock from './CambioMasivoStock';

/**
 * Regularización de inventario: reutiliza el flujo de cambio masivo (AJUSTE_*).
 * Ruta dedicada para menú Dolibarr-like «Regularización de inventario».
 */
const RegularizacionInventario: React.FC = () => <CambioMasivoStock />;

export default RegularizacionInventario;
