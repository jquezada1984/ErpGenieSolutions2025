import React, { useEffect, useMemo } from 'react';
import { Button, Nav } from 'reactstrap';
import { useLocation } from 'react-router-dom';
import { useDispatch, useSelector } from 'react-redux';
import SimpleBar from 'simplebar-react';
import Logo from '../../logo/Logo';
import { ToggleMobileSidebar } from '../../../store/customizer/CustomizerSlice';
import NavItemContainer from './NavItemContainer';
import NavSubMenu from './NavSubMenu';
import store from '../../../store/Store';
import { usePermissions } from '../../../components/authGurad/PermissionsProvider';
import type { MenuItemOrdenado } from '../../../components/authGurad/usePermissions';
import { buildMenuTreeFromFlat } from '../../../utils/menuTree';
import useAuth from '../../../components/authGurad/useAuth';
import * as Icon from 'react-feather';

type RootState = ReturnType<typeof store.getState>;

/** Filtra el árbol del sidebar a ítems permitidos (perfil_menu_permiso vía menuLateralPorPerfil). */
function filtrarItemsPorPermiso(
  items: MenuItemOrdenado[],
  permitidos: Set<string>,
): MenuItemOrdenado[] {
  return items
    .map((item) => {
      const children = item.children?.length
        ? filtrarItemsPorPermiso(item.children, permitidos)
        : [];
      const selfOk = permitidos.has(item.id_item);
      if (!selfOk && children.length === 0) return null;
      return { ...item, children };
    })
    .filter((item): item is MenuItemOrdenado => item != null);
}

const Sidebar = () => {
  const location = useLocation();
  const currentURL = location.pathname.split('/').slice(0, -1).join('/');
  const { user } = useAuth();

  const activeBg = useSelector((state: RootState) => state.customizer.sidebarBg);
  const isFixed = useSelector((state: RootState) => state.customizer.isSidebarFixed);
  const dispatch = useDispatch();
  const selectedMenu = useSelector((state: RootState) => state.mainMenu.selected);

  const { menuLateral, cargarMenuLateral, loadingMenuPrincipal } = usePermissions();

  // Si el Provider aún no tiene secciones (Sidebar montó primero), cargarlas.
  useEffect(() => {
    if (!user?.id_perfil) return;
    if (menuLateral.length === 0) {
      cargarMenuLateral(user.id_perfil);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [user?.id_perfil]);

  const seccionPermitida = useMemo(
    () => (selectedMenu ? menuLateral.find((s) => s.id_seccion === selectedMenu) : undefined),
    [menuLateral, selectedMenu],
  );

  const idsPermitidos = useMemo(() => {
    if (!seccionPermitida?.items?.length) return new Set<string>();
    return new Set(seccionPermitida.items.map((i) => i.id_item));
  }, [seccionPermitida]);

  // Árbol en cliente desde menuLateralPorPerfil (sin round-trip menuLateralOrdenado).
  const itemsFiltrados = useMemo(() => {
    if (!seccionPermitida?.items?.length) return [];
    const arbol = buildMenuTreeFromFlat(
      seccionPermitida.items,
      seccionPermitida.id_seccion,
    ) as MenuItemOrdenado[];
    return filtrarItemsPorPermiso(arbol, idsPermitidos);
  }, [seccionPermitida, idsPermitidos]);

  const convertirItemsADatosSidebar = (items: MenuItemOrdenado[], iconoDefault: React.ReactNode) =>
    items.map((item) => {
      const hasChildren = item.children && item.children.length > 0;
      if (hasChildren) {
        return {
          title: item.etiqueta,
          icon: item.icono ? <i className={item.icono} /> : iconoDefault,
          id: item.id_item,
          children: item.children!.map((child) => ({
            id: child.id_item,
            title: child.etiqueta,
            href: child.ruta || '#',
            icon: child.icono ? <i className={child.icono} /> : <Icon.List size={14} />,
          })),
        };
      }
      if (item.ruta) {
        return {
          title: item.etiqueta,
          icon: item.icono ? <i className={item.icono} /> : iconoDefault,
          id: item.id_item,
          href: item.ruta,
          children: undefined,
        };
      }
      return {
        title: item.etiqueta,
        icon: item.icono ? <i className={item.icono} /> : iconoDefault,
        id: item.id_item,
        children: [] as Array<{ title: string; href: string; icon: React.ReactNode }>,
      };
    });

  const sidebarItems: Array<{
    caption?: string;
    title?: string;
    icon?: React.ReactNode;
    id?: string;
    href?: string;
    children?: Array<{ title: string; href: string; icon: React.ReactNode }>;
  }> = [];

  if (seccionPermitida) {
    sidebarItems.push({ caption: seccionPermitida.nombre });
    if (itemsFiltrados.length) {
      sidebarItems.push(...convertirItemsADatosSidebar(itemsFiltrados, <Icon.Menu size={16} />));
    }
  }

  const mostrarCargandoMenu =
    !!user?.id_perfil && menuLateral.length === 0 && loadingMenuPrincipal;

  return (
    <div className={`sidebarBox shadow bg-${activeBg} ${isFixed ? 'fixedSidebar' : ''}`}>
      <SimpleBar style={{ height: '100%' }}>
        <div className="d-flex p-3 align-items-center">
          <Logo />
          <Button
            size="sm"
            className="ms-auto btn-close d-sm-block d-lg-none"
            onClick={() => dispatch(ToggleMobileSidebar())}
          />
        </div>
        <div className="p-3 pt-1 mt-2">
          {mostrarCargandoMenu ? (
            <div className="text-center py-4">
              <div className="spinner-border text-primary" role="status">
                <span className="visually-hidden">Cargando...</span>
              </div>
              <p className="mt-2 text-muted">Cargando menú...</p>
            </div>
          ) : !selectedMenu || !seccionPermitida ? (
            <p className="text-muted small px-1 mb-0">
              Seleccione un módulo en la barra superior para ver el menú.
            </p>
          ) : (
            <Nav vertical className={activeBg === 'white' ? '' : 'lightText'}>
              {sidebarItems.map((navi, index) => {
                if (navi.caption) {
                  const key = navi.caption || `caption-${index}`;
                  return (
                    <div className="navCaption fw-bold mt-4" key={key}>
                      {navi.caption}
                    </div>
                  );
                }

                if (navi.children) {
                  const key = navi.id || `navi-${index}`;
                  return (
                    <NavSubMenu
                      key={key}
                      icon={navi.icon}
                      title={navi.title}
                      items={navi.children}
                      isUrl={currentURL === navi.href}
                    />
                  );
                }

                const key = navi.id || `item-${index}`;
                return (
                  <NavItemContainer
                    key={key}
                    className={location.pathname === navi.href ? 'activeLink' : ''}
                    to={navi.href}
                    title={navi.title}
                    icon={navi.icon}
                  />
                );
              })}
            </Nav>
          )}
        </div>
      </SimpleBar>
    </div>
  );
};

export default Sidebar;
