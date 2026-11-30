import { test, expect, type Locator, type Page } from '@playwright/test';
import { loginAsE2eUser, ensureEmpresaSeleccionada } from './helpers/auth';
import { e2eCredentialsReady, SKIP_NO_CREDS } from './helpers/env';

/**
 * Recorrido gráfico. Con `npm run test:e2e:visual` Chromium se abre
 * y el cursor se mueve paso a paso antes de cada clic.
 * En CI queda headless y no abre ventana.
 */
const verCursor = !process.env.CI && process.env.E2E_HEADED === '1';

test.use({
  headless: !verCursor,
  launchOptions: { slowMo: verCursor ? 280 : 0 },
  video: verCursor ? 'on' : 'off',
  actionTimeout: 20_000,
  navigationTimeout: 30_000,
});

async function pintarCursor(page: Page) {
  await page.addInitScript(() => {
    const dot = document.createElement('div');
    dot.id = 'e2e-cursor';
    dot.style.cssText = [
      'position:fixed',
      'z-index:2147483647',
      'width:18px',
      'height:18px',
      'margin:-9px 0 0 -9px',
      'border-radius:50%',
      'background:#e11d48',
      'border:2px solid #fff',
      'pointer-events:none',
      'left:0',
      'top:0',
      'box-shadow:0 0 0 4px rgba(225,29,72,.35)',
    ].join(';');
    const place = () => {
      if (!document.body) return;
      document.body.appendChild(dot);
    };
    document.addEventListener('mousemove', (ev) => {
      dot.style.left = `${ev.clientX}px`;
      dot.style.top = `${ev.clientY}px`;
    });
    if (document.body) place();
    else document.addEventListener('DOMContentLoaded', place);
  });
}

async function irYMirar(page: Page, ruta: string, titulo: RegExp) {
  await page.goto(ruta);
  const heading = page.getByRole('heading', { name: titulo });
  await expect(heading).toBeVisible({ timeout: 30_000 });
  await moverYClick(page, heading);
  await expect(page).not.toHaveURL(/\/auth\/login/);
}

async function moverYClick(page: Page, locator: Locator) {
  const box = await locator.boundingBox();
  if (!box) return;
  await page.mouse.move(box.x + box.width / 2, box.y + Math.min(box.height / 2, 24), {
    steps: verCursor ? 30 : 1,
  });
  await page.mouse.click(box.x + 8, box.y + 8);
}

test.describe('Financiero visual @visual', () => {
  test.skip(!e2eCredentialsReady(), SKIP_NO_CREDS);
  test.setTimeout(120_000);

  test('recorre reportes y pantallas nuevas con el cursor', async ({ page }) => {
    await pintarCursor(page);
    await loginAsE2eUser(page);
    await ensureEmpresaSeleccionada(page);

    await irYMirar(page, '/financiero/reportes/facturas', /facturas/i);
    await irYMirar(page, '/financiero/reportes/notas-credito', /notas de crédito/i);
    await irYMirar(page, '/financiero/reportes/notas-debito', /notas de débito/i);
    await irYMirar(page, '/financiero/donaciones', /donaciones/i);
    await irYMirar(page, '/financiero/margenes', /márgenes/i);
    await irYMirar(page, '/financiero/facturas-clientes/estadisticas', /estadísticas de facturas cliente/i);
  });
});
