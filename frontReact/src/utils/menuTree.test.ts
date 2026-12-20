import { describe, expect, it } from 'vitest';
import { buildMenuTreeFromFlat } from './menuTree';

describe('buildMenuTreeFromFlat', () => {
  it('arma raíces e hijos por parent_id y orden', () => {
    const tree = buildMenuTreeFromFlat(
      [
        { id_item: 'p1', etiqueta: 'Productos', parent_id: null, orden: 10 },
        { id_item: 'c2', etiqueta: 'Nuevo', parent_id: 'p1', orden: 2, ruta: '/a/nuevo' },
        { id_item: 'c1', etiqueta: 'Listado', parent_id: 'p1', orden: 1, ruta: '/a' },
        { id_item: 'p2', etiqueta: 'Servicios', parent_id: null, orden: 20 },
      ],
      'sec-1',
    );

    expect(tree).toHaveLength(2);
    expect(tree[0].etiqueta).toBe('Productos');
    expect(tree[0].children?.map((c) => c.etiqueta)).toEqual(['Listado', 'Nuevo']);
    expect(tree[1].etiqueta).toBe('Servicios');
  });

  it('promueve a raíz si el padre no está en el set', () => {
    const tree = buildMenuTreeFromFlat(
      [{ id_item: 'c1', etiqueta: 'Huérfano', parent_id: 'missing', orden: 1, ruta: '/x' }],
      'sec-1',
    );
    expect(tree).toHaveLength(1);
    expect(tree[0].etiqueta).toBe('Huérfano');
  });
});
