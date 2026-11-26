// Servicios de mapas de UniRide:
//  * Ubicación actual del dispositivo (GPS) con manejo de permisos.
//  * Cálculo de la ruta entre dos puntos para dibujarla en Google Maps.

import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

import '../models/models.dart';

/// Resultado del cálculo de una ruta.
class RutaCalculada {
  const RutaCalculada({
    required this.puntos,
    required this.distanciaKm,
    required this.minutos,
    this.aproximada = false,
  });

  final List<LatLng> puntos;
  final double distanciaKm;
  final int minutos;

  /// true si no hubo internet / servicio y se dibujó una línea recta.
  final bool aproximada;

  String get distanciaTexto => Formato.distancia(distanciaKm);

  String get duracionTexto {
    if (minutos >= 60) {
      final int m = minutos % 60;
      return m == 0 ? '${minutos ~/ 60} h' : '${minutos ~/ 60} h $m min';
    }
    return '$minutos min';
  }
}

class UbicacionService {
  const UbicacionService._();

  /// Centro por defecto: UTS Bucaramanga.
  static const LatLng centroUts = LatLng(7.1281, -73.1182);

  /// Pide permiso y devuelve la ubicación actual, o lanza un mensaje legible.
  static Future<LatLng> ubicacionActual() async {
    final bool activo = await Geolocator.isLocationServiceEnabled();
    if (!activo) {
      throw const UbicacionException(
          'Activa la ubicación (GPS) del celular para continuar');
    }
    LocationPermission permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
    }
    if (permiso == LocationPermission.denied) {
      throw const UbicacionException('Necesitamos permiso de ubicación');
    }
    if (permiso == LocationPermission.deniedForever) {
      throw const UbicacionException(
          'El permiso de ubicación está bloqueado. Actívalo en Ajustes > Apps > UniRide');
    }
    final Position p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    ).timeout(const Duration(seconds: 15));
    return LatLng(p.latitude, p.longitude);
  }

  /// true si la app ya tiene permiso de ubicación (sin preguntar).
  static Future<bool> tienePermiso() async {
    final LocationPermission p = await Geolocator.checkPermission();
    return p == LocationPermission.always || p == LocationPermission.whileInUse;
  }

  /// Flujo de posiciones del GPS (cada 15 metros) para el seguimiento en vivo.
  static Stream<LatLng> seguirPosicion() => Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 15,
        ),
      ).map((Position p) => LatLng(p.latitude, p.longitude));

  /// Nombre sugerido para un punto: el lugar frecuente más cercano.
  static String nombreSugerido(LatLng punto) {
    Lugar? cercano;
    double mejor = double.infinity;
    for (final Lugar l in Lugar.frecuentes) {
      final double d = l.distanciaKm(punto.latitude, punto.longitude);
      if (d < mejor) {
        mejor = d;
        cercano = l;
      }
    }
    if (cercano != null && mejor <= 1.5) return cercano.nombre;
    if (cercano != null && mejor <= 4) return 'Cerca de ${cercano.nombre}';
    return 'Punto en el mapa';
  }

  /// Calcula la ruta en carro entre dos puntos usando el servicio público
  /// OSRM (gratuito, sin clave). Si no hay conexión, devuelve una línea recta.
  /// [paradas] son los puntos de recogida de los pasajeros (en orden).
  static Future<RutaCalculada> calcularRuta(LatLng origen, LatLng destino,
      {List<LatLng> paradas = const <LatLng>[]}) async {
    final String puntos = <LatLng>[origen, ...paradas, destino]
        .map((LatLng p) => '${p.longitude},${p.latitude}')
        .join(';');
    final Uri uri = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/$puntos'
      '?overview=full&geometries=polyline',
    );
    try {
      final http.Response r =
          await http.get(uri).timeout(const Duration(seconds: 12));
      if (r.statusCode == 200) {
        final Map<String, dynamic> data =
            jsonDecode(r.body) as Map<String, dynamic>;
        final List<dynamic> rutas = (data['routes'] as List<dynamic>?) ?? <dynamic>[];
        if (rutas.isNotEmpty) {
          final Map<String, dynamic> ruta = rutas.first as Map<String, dynamic>;
          final List<LatLng> puntos =
              decodificarPolilinea(ruta['geometry'] as String);
          if (puntos.isNotEmpty) {
            return RutaCalculada(
              puntos: puntos,
              distanciaKm: ((ruta['distance'] as num?) ?? 0) / 1000,
              minutos: (((ruta['duration'] as num?) ?? 0) / 60).round(),
            );
          }
        }
      }
    } catch (_) {
      // Se usa la ruta aproximada.
    }
    final double km = distanciaEntreKm(origen.latitude, origen.longitude,
        destino.latitude, destino.longitude);
    return RutaCalculada(
      puntos: <LatLng>[origen, ...paradas, destino],
      distanciaKm: km,
      minutos: (km / 30 * 60).round(), // ~30 km/h en ciudad
      aproximada: true,
    );
  }

  /// Decodifica una polilínea codificada (formato de Google, precisión 5).
  static List<LatLng> decodificarPolilinea(String encoded) {
    final List<LatLng> puntos = <LatLng>[];
    int index = 0;
    int lat = 0;
    int lng = 0;
    while (index < encoded.length) {
      int result = 0;
      int shift = 0;
      int b;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < encoded.length);
      lat += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

      result = 0;
      shift = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < encoded.length);
      lng += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

      puntos.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return puntos;
  }
}

/// Error de ubicación con mensaje legible.
class UbicacionException implements Exception {
  const UbicacionException(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}
