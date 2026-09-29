// This file is public by design: Firebase web configuration identifies an app,
// but it is not a server credential.  Do not put an Admin SDK JSON key here.
// Create console-config.js beside this file and fill this from Firebase Console
// > Project settings > Your apps > Web app > SDK setup and configuration.
window.PUSH_CONSOLE_FIREBASE_CONFIG = {
  apiKey: "PASTE_WEB_API_KEY",
  authDomain: "notification-6cb82.firebaseapp.com",
  projectId: "notification-6cb82",
  appId: "PASTE_WEB_APP_ID"
};

// Pages Function is deployed with this same website, so this path never puts
// a server credential in the browser and never needs CORS configuration.
window.PUSH_CONSOLE_API_ENDPOINT = "/api/send";
