// Prueba de humo: la pantalla de inicio de sesión se muestra completa.
// (No necesita Firebase: solo se dibuja la interfaz.)

import 'package:flutter_test/flutter_test.dart';

import 'package:uniride/main.dart';
import 'package:uniride/pages/login_page.dart';

void main() {
  testWidgets('UniRide muestra la pantalla de inicio de sesión',
      (WidgetTester tester) async {
    await tester.pumpWidget(const UniRideApp(inicio: LoginPage()));
    await tester.pump();

    expect(find.text('UniRide'), findsOneWidget);
    expect(find.text('INICIAR SESIÓN'), findsOneWidget);
    expect(find.text('REGISTRARSE'), findsOneWidget);
    expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);
  });
}
