/* Copy firebase-config.js.example to firebase-config.js and add your Firebase web app config. */
importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js');
importScripts('./firebase-config.js');

firebase.initializeApp(self.firebaseConfig);
const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const title = payload.notification?.title || 'AmarGhor';
  const options = {
    body: payload.notification?.body || '',
    icon: './icons/app_icon_192.png',
    data: payload.data || {},
  };
  self.registration.showNotification(title, options);
});
