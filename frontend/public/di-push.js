// Service worker exclusivamente para avisos: sin caché de recursos ni datos de cuentas.
self.addEventListener('push', event => {
  const es = !self.navigator.language || self.navigator.language.toLowerCase().startsWith('es');
  event.waitUntil(self.registration.showNotification(es ? 'Dirección de Informática' : 'Computer Science Office', {
    body: es ? 'Hay una actualización administrativa. Inicie sesión para consultar sus avisos.' : 'There is an administrative update. Sign in to view your notices.',
    tag: 'di-aviso-administrativo', renotify: false
  }));
});
self.addEventListener('notificationclick', event => {
  event.notification.close();
  event.waitUntil(clients.openWindow(new URL('/', self.location.origin).href));
});
