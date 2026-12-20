import React, { createContext, useContext } from 'react';
import {
  usePermissionsState,
  type UsePermissionsReturn,
} from './usePermissions';

const PermissionsContext = createContext<UsePermissionsReturn | null>(null);

/**
 * Un solo estado de menú/permisos para Header + Sidebar (+ Auth).
 * Sin esto, cada usePermissions() tenía estado propio y el menú quedaba vacío.
 */
export const PermissionsProvider: React.FC<{ children: React.ReactNode }> = ({
  children,
}) => {
  const value = usePermissionsState();
  return (
    <PermissionsContext.Provider value={value}>{children}</PermissionsContext.Provider>
  );
};

export function usePermissions(): UsePermissionsReturn {
  const ctx = useContext(PermissionsContext);
  if (!ctx) {
    throw new Error('usePermissions debe usarse dentro de PermissionsProvider');
  }
  return ctx;
}
