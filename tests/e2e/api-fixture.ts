import { test as base, expect } from '@playwright/test';

// Context-wide isolation, including additional tabs. Specific page routes take
// precedence. Only these two passive GETs have a default successful response.
export const test = base.extend<{ isolatedApi: void }>({
  isolatedApi: [async ({ context }, use) => {
    const unexpected: string[] = [];
    await context.route('**/api/**', async route => {
      const request = route.request();
      const url = new URL(request.url());
      const method = request.method();
      if (url.origin === 'http://127.0.0.1:5173' && method === 'GET') {
        if (url.pathname === '/api/publicaciones' && url.searchParams.get('pagina') === '1') {
          return route.fulfill({ json: [] });
        }
        if (url.pathname === '/api/cuenta/transferencias' && !url.search && request.headers().authorization === 'Bearer ' + 'x'.repeat(43)) {
          return route.fulfill({ json: { director: false, candidatos: [], registros: [] } });
        }
      }
      unexpected.push(`${method} ${url.pathname}`);
      return route.fulfill({ status: 503, json: { message: 'API simulada no configurada' } });
    });
    await use();
    expect(unexpected, 'Solicitudes sin simulación explícita (ninguna llega al backend)').toEqual([]);
  }, { auto: true }],
});
export { expect };
