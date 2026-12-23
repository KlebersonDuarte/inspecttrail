import * as core from './firebase/firebase-app.js';
import * as auth from './firebase/firebase-auth.js';

window.firebase_core = core;
window.firebase_auth = auth;
window.flutterfire_ignore_scripts = ['messaging'];

const app = document.createElement('script');
app.src = 'flutter_bootstrap.js';
document.body.append(app);
