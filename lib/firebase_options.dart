import 'package:firebase_core/firebase_core.dart';

/// Firebase settings for the web version (Safari on iPhone, any browser).
///
/// Android doesn't use this: it reads android/app/google-services.json.
/// Values come from Firebase console → Project settings → Your apps →
/// "Tkeeping Simple Web" → SDK setup and configuration → Config. They are public
/// identifiers, not secrets; access is controlled by firestore.rules.
class WebFirebaseOptions {
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCl83nfV7pNLl4qbVO1TNun8zwR10kcg84',
    appId: '1:290482989859:web:cc74352803500db4833a96',
    messagingSenderId: '290482989859',
    projectId: 'tkeeping-simple',
    authDomain: 'tkeeping-simple.firebaseapp.com',
    storageBucket: 'tkeeping-simple.firebasestorage.app',
  );

  static bool get isConfigured => !web.apiKey.startsWith('REPLACE_');
}
