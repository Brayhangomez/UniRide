// UniRide · Transporte compartido entre estudiantes.
// Punto de entrada de la aplicación móvil.

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/database_helper.dart';
import 'firebase_config.dart';
import 'models/models.dart';
import 'pages/home_shell.dart';
import 'pages/login_page.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Datos del proyecto de Firebase (ver lib/firebase_config.dart).
  await Firebase.initializeApp(options: FirebaseConfig.android);
  runApp(const UniRideApp());
}

class UniRideApp extends StatelessWidget {
  const UniRideApp({super.key, this.inicio});

  /// Pantalla inicial (se puede reemplazar en las pruebas).
  final Widget? inicio;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UniRide',
      debugShowCheckedModeBanner: false,
      theme: UniTheme.build(),
      // Sin estos delegados, showDatePicker(locale: es) lanza una excepción.
      locale: const Locale('es', 'CO'),
      supportedLocales: const <Locale>[
        Locale('es', 'CO'),
        Locale('es'),
        Locale('en'),
      ],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: inicio ?? const ArranquePage(),
    );
  }
}

/// Revisa si ya hay una sesión abierta (Firebase la conserva aunque se
/// cierre la app) y abre la aplicación o el login.
class ArranquePage extends StatefulWidget {
  const ArranquePage({super.key});

  @override
  State<ArranquePage> createState() => _ArranquePageState();
}

class _ArranquePageState extends State<ArranquePage> {
  @override
  void initState() {
    super.initState();
    _revisarSesion();
  }

  Future<void> _revisarSesion() async {
    Usuario? usuario;
    try {
      usuario = await DatabaseHelper.instancia.usuarioActual();
    } catch (_) {
      usuario = null;
    }
    if (!mounted) return;
    final Usuario? u = usuario;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => u == null ? const LoginPage() : HomeShell(usuario: u),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: UniColors.azul,
      body: Center(
        child: CircularProgressIndicator(color: UniColors.amarillo),
      ),
    );
  }
}
