// Service worker لإشعارات الويب وهو مقفول (Firebase Cloud Messaging).
// الخطوات:
//   1) بعد `flutter create .` انسخ الملف ده إلى  web/firebase-messaging-sw.js  (لازم يكون في جذر مجلد web).
//   2) بدّل القيم اللي تحت بقيم تطبيق الويب من Firebase Console → Project settings → Your apps (Web).
//      (دي نفس قيم --dart-define بتاعة FIREBASE_*، ومفاتيح عامة مش أسرار.)
// الـservice worker مش بيقدر يقرأ --dart-define، عشان كده القيم لازم تتكتب هنا.
// لو تغيّرت نسخة Firebase JS اللي بيستخدمها المتصفح مع firebase_messaging، حدّث رقم النسخة تحت.
importScripts('https://www.gstatic.com/firebasejs/10.7.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.7.0/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'FIREBASE_API_KEY',
  appId: 'FIREBASE_WEB_APP_ID',
  messagingSenderId: 'FIREBASE_SENDER_ID',
  projectId: 'FIREBASE_PROJECT_ID',
});

// بنبعت رسائل من نوع notification، فالمتصفح بيعرضها لوحده وهو مقفول
// والضغط عليها بيفتح الرابط اللي جاي في الرسالة (webpush.fcm_options.link).
firebase.messaging();
