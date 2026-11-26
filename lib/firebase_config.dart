// Configuración de Firebase para UniRide.
//
// Estos valores salen del archivo google-services.json que se descarga en
// la consola de Firebase (Configuración del proyecto > Tus apps > Android):
//
//   apiKey            -> client[0].api_key[0].current_key
//   appId             -> client[0].client_info.mobilesdk_app_id
//   messagingSenderId -> project_info.project_number
//   projectId         -> project_info.project_id
//   storageBucket     -> project_info.storage_bucket

import 'package:firebase_core/firebase_core.dart';

class FirebaseConfig {
  const FirebaseConfig._();

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDNHS2XZp_R92diVCyRxR7mcIN7GlVgq6A',
    appId: '1:737809758545:android:9eee55e2ecee27dd60fb70',
    messagingSenderId: '737809758545',
    projectId: 'uniride-f3e49',
    storageBucket: 'uniride-f3e49.firebasestorage.app',
  );

  /// true cuando ya se pegaron los datos reales del proyecto.
  static bool get configurado => true;
}
