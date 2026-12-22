import { mountDesk } from './panel.mjs';

async function prepareSignIn() {
  const response = await fetch('./config.json', {cache: 'no-store', credentials: 'omit', redirect: 'error'});
  if (!response.ok) throw new Error('Unavailable configuration.');
  const {apiKey, authDomain, projectId, appId} = await response.json();
  if (![apiKey, authDomain, projectId, appId].every(value => typeof value === 'string' && value.trim()))
    throw new Error('Incomplete configuration.');
  // Public web configuration, not a service identity. Never request staff roles or
  // credentials in the browser; the server decides every read and mutation.
  const [{initializeApp}, authSdk] = await Promise.all([
    import('https://www.gstatic.com/firebasejs/13.5.1/firebase-app.js'),
    import('https://www.gstatic.com/firebasejs/13.5.1/firebase-auth.js'),
  ]);
  const app = initializeApp({apiKey, authDomain, projectId, appId}, 'moderation-panel');
  const auth = authSdk.initializeAuth(app, {
    persistence: authSdk.inMemoryPersistence,
    popupRedirectResolver: authSdk.browserPopupRedirectResolver,
  });
  const provider = new authSdk.GoogleAuthProvider();
  provider.setCustomParameters({prompt: 'select_account'});
  return {
    signIn: async () => {
      const {user} = await authSdk.signInWithPopup(auth, provider);
      return () => auth.currentUser?.uid === user.uid ? user.getIdToken() : null;
    },
    signOut: () => authSdk.signOut(auth),
  };
}

const desk = mountDesk(document);
prepareSignIn().then(desk.ready, desk.unavailable);
// Don't restore case evidence from the browser's back/forward cache.
window.addEventListener('pagehide', desk.clear);
window.addEventListener('pageshow', event => { if (event.persisted) location.reload(); });
