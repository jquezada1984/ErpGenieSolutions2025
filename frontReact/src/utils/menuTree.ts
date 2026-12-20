/**
 * Arma árbol de menú lateral desde ítems planos (menuLateralPorPerfil).
 * Evita el 2º round-trip a menuLateralOrdenado al cambiar de sección.
 */

export type MenuFlatItem = {
  id_item: string;
  etiqueta: string;
  ruta?: string | null;
  icono?: string | null;
  parent_id?: string | null;
  orden?: number | null;
  es_clickable?: boolean | null;
  permitido?: boolean;
};

export type MenuTreeItem = {
  id_item: string;
  id_seccion: string;
  parent_id?: string;
  etiqueta: string;
  icono?: string;
  ruta?: string;
  es_clickable: boolean;
  orden: number;
  muestra_badge: boolean;
  badge_text?: string;
  estado: boolean;
  children?: MenuTreeItem[];
};

export function buildMenuTreeFromFlat(
  items: MenuFlatItem[],
  id_seccion: string,
): MenuTreeItem[] {
  const byId = new Map<string, MenuTreeItem>();

  for (const row of items) {
    byId.set(row.id_item, {
      id_item: row.id_item,
      id_seccion,
      parent_id: row.parent_id || undefined,
      etiqueta: row.etiqueta,
      icono: row.icono || undefined,
      ruta: row.ruta || undefined,
      es_clickable: row.es_clickable ?? !!row.ruta,
      orden: Number(row.orden ?? 0),
      muestra_badge: false,
      estado: true,
      children: [],
    });
  }

  const roots: MenuTreeItem[] = [];
  byId.forEach((item) => {
    if (!item.parent_id) {
      roots.push(item);
      return;
    }
    const padre = byId.get(item.parent_id);
    if (padre) {
      if (!padre.children) padre.children = [];
      padre.children.push(item);
    } else {
      // Padre sin permiso: promover a raíz para no perder el hijo
      roots.push(item);
    }
  });

  const sortRec = (list: MenuTreeItem[]) => {
    list.sort((a, b) => a.orden - b.orden);
    list.forEach((n) => {
      if (n.children?.length) sortRec(n.children);
    });
  };
  sortRec(roots);
  return roots;
}
