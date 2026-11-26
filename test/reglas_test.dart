// Pruebas unitarias de las reglas de negocio de UniRide (sin Firebase).

import 'package:flutter_test/flutter_test.dart';

import 'package:uniride/models/models.dart';
import 'package:uniride/services/ubicacion_service.dart';

void main() {
  group('RN-01 correo institucional', () {
    test('acepta correos @uts.edu.co', () {
      expect(esCorreoInstitucional('juan.perez@uts.edu.co'), isTrue);
      expect(esCorreoInstitucional('  Juan.Perez@UTS.edu.co '), isTrue);
    });
    test('rechaza otros dominios', () {
      expect(esCorreoInstitucional('juan@gmail.com'), isFalse);
      expect(esCorreoInstitucional('juan@uts.edu.co.fake.com'), isFalse);
      expect(esCorreoInstitucional('juan@hotmail.com'), isFalse);
      expect(esCorreoInstitucional('uts.edu.co'), isFalse);
    });
  });

  group('RN-08 precio con separador de miles', () {
    test('formatea pesos', () {
      expect(Formato.pesos(3000), r'$3.000');
      expect(Formato.pesos(500), r'$500');
      expect(Formato.pesos(1250000), r'$1.250.000');
    });
  });

  group('RN-10 fechas y horas', () {
    test('formato largo', () {
      expect(Fechas.larga('2025-08-28'), '28 de agosto de 2025');
    });
    test('hora en 12 horas', () {
      expect(Fechas.hora('06:30'), '6:30 AM');
      expect(Fechas.hora('17:05'), '5:05 PM');
    });
    test('minutos desde medianoche', () {
      expect(Fechas.minutos('06:30'), 390);
    });
  });

  group('Estados de solicitud', () {
    test('solo pendiente y confirmada ocupan cupo', () {
      expect(EstadoSolicitud.ocupaCupo(EstadoSolicitud.pendiente), isTrue);
      expect(EstadoSolicitud.ocupaCupo(EstadoSolicitud.confirmada), isTrue);
      expect(EstadoSolicitud.ocupaCupo(EstadoSolicitud.rechazada), isFalse);
      expect(EstadoSolicitud.ocupaCupo(EstadoSolicitud.cancelada), isFalse);
    });
    test('solo se califica un viaje finalizado y confirmado', () {
      final Solicitud s = Solicitud(
        viajeId: 'v1',
        pasajeroId: 'p1',
        estado: EstadoSolicitud.confirmada,
        viajeEstado: EstadoViaje.finalizado,
      );
      expect(s.puedeCalificar, isTrue);
    });
  });

  group('Mapas', () {
    test('distancia Girón - UTS es de unos 7 km', () {
      final double km = distanciaEntreKm(7.0682, -73.1698, 7.1281, -73.1182);
      expect(km, greaterThan(6));
      expect(km, lessThan(10));
    });
    test('decodifica una polilínea de Google', () {
      final puntos =
          UbicacionService.decodificarPolilinea('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
      expect(puntos.length, 3);
      expect(puntos.first.latitude, closeTo(38.5, 0.0001));
      expect(puntos.first.longitude, closeTo(-120.2, 0.0001));
    });
  });
}
