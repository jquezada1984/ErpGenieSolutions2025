# Lecciones (leer antes de cada paso)

Una línea por lección, con fecha. Se añaden desde las notas `--tipo leccion` de las ejecuciones (ver `MEJORAR.md`).

- 2026-12 · Sin filas en `perfil_menu_permiso` el usuario no ve **ni el menú superior ni el lateral**. Todo `menu_item` nuevo necesita permisos para los perfiles admin de cada empresa (`docs/sql/2026-12-23_permisos_admin_todos_items.sql`).
- 2026-12 · Los perfiles son por empresa (`perfil.id_empresa`): dar permisos a un solo perfil deja sin menú a las demás empresas.
- 2026-12 · `docs/BaseDatos.sql` está desfasado: no usarlo como esquema. Buscar en `docs/sql/`, `**/migrations/**` y verificar con `03-verificar-sql`.
- 2026-12 · `CREATE TABLE IF NOT EXISTS` sobre una tabla existente no añade columnas: usar `ALTER TABLE … ADD COLUMN IF NOT EXISTS`.
- 2026-12 · La validación de empresa en GraphQL del gateway (`assertGastoEmpresaAlignment`) solo cubría Gastos; Comercial quedó sin ella. Los módulos nuevos deben añadirse ahí (criterio C-G3).
- 2026-12 · CORS: el front corre en `http://localhost:3000`; `127.0.0.1` no está en los orígenes permitidos.
- 2026-12 · Windows/PowerShell: usar `python` (no `python3`); no hay heredoc de bash; evitar `python -c` con `$` dentro. Mejor escribir un archivo y ejecutarlo.
- 2026-12 · Docker Desktop puede estar apagado: los checks de compilación TS lo detectan y fallan con aviso; no darlos por buenos.
- 2026-12 · Nunca cambiar contraseñas, usuarios ni perfiles, ni aplicar SQL en la BD desde la fábrica: es la puerta humana.
- 2026-12 · Por debajo de 992 px (breakpoint `lg`) el menú superior se oculta: no es un bug del módulo.
