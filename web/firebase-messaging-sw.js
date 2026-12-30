// Service worker do Firebase Cloud Messaging (feature 13):
// recebe push com o app fechado/em segundo plano e mostra a
// notificação. Registrado pelo script em index.html com escopo
// próprio (firebase-cloud-messaging-push-scope/) dentro da pasta
// do app, para funcionar no GitHub Pages sem brigar com o
// service worker do Flutter. A config do projeto (QA ou
// produção) vem na query string do registro.
importScripts(
  'https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js');
importScripts(
  'https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js');

var params = new URL(self.location.href).searchParams;
firebase.initializeApp({
  apiKey: params.get('apiKey'),
  authDomain: params.get('authDomain'),
  projectId: params.get('projectId'),
  storageBucket: params.get('storageBucket'),
  messagingSenderId: params.get('messagingSenderId'),
  appId: params.get('appId')
});

var messaging = firebase.messaging();

messaging.onBackgroundMessage(function (payload) {
  var n = payload.notification || {};
  var d = payload.data || {};
  self.registration.showNotification(n.title || d.titulo || 'Rente', {
    body: n.body || d.corpo || '',
    icon: 'icons/Icon-192.png',
    badge: 'icons/Icon-192.png',
    data: { url: d.url || './' }
  });
});

self.addEventListener('notificationclick', function (event) {
  event.notification.close();
  var url = (event.notification.data && event.notification.data.url) || './';
  event.waitUntil(
    clients.matchAll({ type: 'window', includeUncontrolled: true })
      .then(function (janelas) {
        for (var i = 0; i < janelas.length; i++) {
          if ('focus' in janelas[i]) return janelas[i].focus();
        }
        return clients.openWindow(url);
      })
  );
});
