// Modelo de datos de UniRide: usuarios (pasajeros y conductores), vehículos,
// viajes, solicitudes de cupo y calificaciones. Los datos viven en Cloud
// Firestore, por eso los identificadores son textos (ids de documento).

import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Dominio de correo permitido: solo estudiantes de las UTS (RN-01).
const String kDominioInstitucional = '@uts.edu.co';

/// Si es true, el usuario debe confirmar su correo institucional (enlace que
/// llega a su bandeja) antes de publicar rutas o solicitar cupos.
const bool kExigirCorreoVerificado = false;

/// Valida que el correo sea institucional (termina en @uts.edu.co).
bool esCorreoInstitucional(String correo) {
  final String c = correo.trim().toLowerCase();
  return RegExp(r'^[a-z0-9._%+\-]+@uts\.edu\.co$').hasMatch(c);
}

/// Rol que puede seleccionar el usuario al registrarse.
enum Rol {
  pasajero('PASAJERO', 'Busca viajes disponibles y elige el que prefieras.'),
  conductor('CONDUCTOR', 'Ofrece un viaje y lleva pasajeros.');

  const Rol(this.etiqueta, this.descripcion);

  final String etiqueta;
  final String descripcion;

  static Rol desdeTexto(String? texto) =>
      texto == 'conductor' ? Rol.conductor : Rol.pasajero;
}

/// Estados posibles de una solicitud de cupo.
class EstadoSolicitud {
  const EstadoSolicitud._();

  static const String pendiente = 'pendiente';
  static const String confirmada = 'confirmada';
  static const String rechazada = 'rechazada';
  static const String cancelada = 'cancelada';

  /// Estados que ocupan un cupo del viaje.
  static bool ocupaCupo(String estado) =>
      estado == pendiente || estado == confirmada;

  static String etiqueta(String estado) {
    switch (estado) {
      case confirmada:
        return 'Confirmado';
      case rechazada:
        return 'Rechazado';
      case cancelada:
        return 'Cancelado';
      default:
        return 'Pendiente';
    }
  }

  static Color color(String estado) {
    switch (estado) {
      case confirmada:
        return UniColors.verde;
      case rechazada:
        return const Color(0xFFE0524C);
      case cancelada:
        return UniColors.textoSuave;
      default:
        return UniColors.amarillo;
    }
  }
}

/// Estados del viaje publicado por el conductor.
class EstadoViaje {
  const EstadoViaje._();

  static const String activo = 'activo'; // Publicado, recibe solicitudes.
  static const String enCurso = 'en_curso'; // El conductor va en camino.
  static const String finalizado = 'finalizado';

  static String etiqueta(String estado) {
    switch (estado) {
      case enCurso:
        return 'En curso';
      case finalizado:
        return 'Finalizado';
      default:
        return 'Activo';
    }
  }

  static Color color(String estado) {
    switch (estado) {
      case enCurso:
        return UniColors.azul;
      case finalizado:
        return UniColors.textoSuave;
      default:
        return UniColors.verde;
    }
  }
}

/// Lee un número de Firestore (puede venir como int o double).
double _aDouble(Object? v, [double defecto = 0]) =>
    v is num ? v.toDouble() : defecto;

int _aInt(Object? v, [int defecto = 0]) => v is num ? v.toInt() : defecto;

/// Punto geográfico con nombre (origen, destino o punto de recogida).
class Lugar {
  const Lugar({required this.nombre, required this.lat, required this.lng});

  final String nombre;
  final double lat;
  final double lng;

  /// Distancia en kilómetros a otro punto (fórmula de Haversine).
  double distanciaKm(double otraLat, double otraLng) =>
      distanciaEntreKm(lat, lng, otraLat, otraLng);

  /// Lugares frecuentes del área metropolitana de Bucaramanga.
  static const List<Lugar> frecuentes = <Lugar>[
    Lugar(nombre: 'UTS', lat: 7.1281, lng: -73.1182),
    Lugar(nombre: 'Girón', lat: 7.0682, lng: -73.1698),
    Lugar(nombre: 'Floridablanca', lat: 7.0622, lng: -73.0864),
    Lugar(nombre: 'Piedecuesta', lat: 6.9878, lng: -73.0499),
    Lugar(nombre: 'Cabecera', lat: 7.1180, lng: -73.1070),
    Lugar(nombre: 'Centro Bucaramanga', lat: 7.1193, lng: -73.1227),
    Lugar(nombre: 'Cañaveral', lat: 7.0703, lng: -73.1040),
    Lugar(nombre: 'Provenza', lat: 7.0990, lng: -73.1100),
  ];
}

/// Distancia en km entre dos coordenadas (Haversine).
double distanciaEntreKm(double lat1, double lng1, double lat2, double lng2) {
  const double radioTierra = 6371;
  double rad(double g) => g * math.pi / 180;
  final double dLat = rad(lat2 - lat1);
  final double dLng = rad(lng2 - lng1);
  final double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return radioTierra * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

/// Vehículo registrado por un conductor.
class Vehiculo {
  const Vehiculo({this.modelo = '', this.placa = '', this.color = ''});

  final String modelo; // "Chevrolet Spark"
  final String placa; // "ABC-123"
  final String color;

  bool get registrado => modelo.isNotEmpty && placa.isNotEmpty;

  factory Vehiculo.fromMap(Map<String, dynamic>? mapa) => Vehiculo(
        modelo: (mapa?['modelo'] as String?) ?? '',
        placa: (mapa?['placa'] as String?) ?? '',
        color: (mapa?['color'] as String?) ?? '',
      );

  Map<String, dynamic> toMap() => {
        'modelo': modelo,
        'placa': placa.trim().toUpperCase(),
        'color': color,
      };

  @override
  String toString() =>
      registrado ? '$modelo${color.isEmpty ? '' : ' $color'} — Placa: $placa' : 'Sin vehículo';
}

/// Usuario de la plataforma (estudiante pasajero o conductor).
class Usuario {
  final String? id; // uid de Firebase Authentication.
  final String nombre;
  final String correo;
  final Rol rol;
  final String telefono;
  final double calificacion;
  final int numCalificaciones;
  final bool verificado;
  final Vehiculo vehiculo;

  Usuario({
    this.id,
    required this.nombre,
    required this.correo,
    required this.rol,
    this.telefono = '',
    this.calificacion = 5.0,
    this.numCalificaciones = 0,
    this.verificado = false,
    this.vehiculo = const Vehiculo(),
  });

  factory Usuario.fromMap(String id, Map<String, dynamic> mapa) => Usuario(
        id: id,
        nombre: (mapa['nombre'] as String?) ?? '',
        correo: (mapa['correo'] as String?) ?? '',
        rol: Rol.desdeTexto(mapa['rol'] as String?),
        telefono: (mapa['telefono'] as String?) ?? '',
        calificacion: _aDouble(mapa['calificacion'], 5.0),
        numCalificaciones: _aInt(mapa['numCalificaciones']),
        verificado: (mapa['verificado'] as bool?) ?? false,
        vehiculo: Vehiculo.fromMap(mapa['vehiculo'] as Map<String, dynamic>?),
      );

  Map<String, dynamic> toMap() => {
        'nombre': nombre,
        // El correo se normaliza para evitar cuentas duplicadas (RF-13).
        'correo': correo.trim().toLowerCase(),
        'rol': rol.name,
        'telefono': telefono,
        'calificacion': calificacion,
        'numCalificaciones': numCalificaciones,
        'verificado': verificado,
        'vehiculo': vehiculo.toMap(),
      };

  Usuario copyWith({bool? verificado, double? calificacion, Vehiculo? vehiculo}) =>
      Usuario(
        id: id,
        nombre: nombre,
        correo: correo,
        rol: rol,
        telefono: telefono,
        calificacion: calificacion ?? this.calificacion,
        numCalificaciones: numCalificaciones,
        verificado: verificado ?? this.verificado,
        vehiculo: vehiculo ?? this.vehiculo,
      );

  /// Iniciales para el avatar de la interfaz.
  String get iniciales {
    final List<String> partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '?';
    if (partes.length == 1) return partes.first.substring(0, 1).toUpperCase();
    return (partes[0].substring(0, 1) + partes[1].substring(0, 1)).toUpperCase();
  }
}

/// Viaje publicado por un conductor y buscado por los pasajeros.
class Viaje {
  final String? id;
  final String conductorId;
  final String conductorNombre;
  final double calificacion;
  final bool verificado;
  final String origen;
  final String destino;
  final double origenLat;
  final double origenLng;
  final double destinoLat;
  final double destinoLng;
  final String fecha; // yyyy-MM-dd
  final String horaInicio; // HH:mm
  final String horaFin; // HH:mm
  final int cuposTotales;
  final int cuposDisponibles;
  final int precio;
  final String vehiculo;
  final String placa;
  final String puntoRecogida;
  final String notas;
  final String estado;
  // Ubicación del conductor en tiempo real (solo mientras el viaje está en curso).
  final double? conductorLat;
  final double? conductorLng;
  final DateTime? ubicacionActualizada;

  Viaje({
    this.id,
    required this.conductorId,
    this.conductorNombre = '',
    this.calificacion = 5.0,
    this.verificado = false,
    required this.origen,
    required this.destino,
    this.origenLat = 0,
    this.origenLng = 0,
    this.destinoLat = 0,
    this.destinoLng = 0,
    required this.fecha,
    required this.horaInicio,
    required this.horaFin,
    this.cuposTotales = 4,
    this.cuposDisponibles = 4,
    this.precio = 0,
    this.vehiculo = '',
    this.placa = '',
    this.puntoRecogida = '',
    this.notas = '',
    this.estado = EstadoViaje.activo,
    this.conductorLat,
    this.conductorLng,
    this.ubicacionActualizada,
  });

  factory Viaje.fromMap(String id, Map<String, dynamic> mapa) {
    final Object? actualizada = mapa['ubicacionActualizada'];
    return Viaje(
      id: id,
      conductorId: (mapa['conductorId'] as String?) ?? '',
      conductorNombre: (mapa['conductorNombre'] as String?) ?? '',
      calificacion: _aDouble(mapa['calificacion'], 5.0),
      verificado: (mapa['verificado'] as bool?) ?? false,
      origen: (mapa['origen'] as String?) ?? '',
      destino: (mapa['destino'] as String?) ?? '',
      origenLat: _aDouble(mapa['origenLat']),
      origenLng: _aDouble(mapa['origenLng']),
      destinoLat: _aDouble(mapa['destinoLat']),
      destinoLng: _aDouble(mapa['destinoLng']),
      fecha: (mapa['fecha'] as String?) ?? '',
      horaInicio: (mapa['horaInicio'] as String?) ?? '',
      horaFin: (mapa['horaFin'] as String?) ?? '',
      cuposTotales: _aInt(mapa['cuposTotales']),
      cuposDisponibles: _aInt(mapa['cuposDisponibles']),
      precio: _aInt(mapa['precio']),
      vehiculo: (mapa['vehiculo'] as String?) ?? '',
      placa: (mapa['placa'] as String?) ?? '',
      puntoRecogida: (mapa['puntoRecogida'] as String?) ?? '',
      notas: (mapa['notas'] as String?) ?? '',
      estado: (mapa['estado'] as String?) ?? EstadoViaje.activo,
      conductorLat: (mapa['conductorLat'] as num?)?.toDouble(),
      conductorLng: (mapa['conductorLng'] as num?)?.toDouble(),
      ubicacionActualizada:
          actualizada is Timestamp ? actualizada.toDate() : null,
    );
  }

  Map<String, dynamic> toMap() => {
        'conductorId': conductorId,
        'conductorNombre': conductorNombre,
        'calificacion': calificacion,
        'verificado': verificado,
        'origen': origen,
        'destino': destino,
        'origenLat': origenLat,
        'origenLng': origenLng,
        'destinoLat': destinoLat,
        'destinoLng': destinoLng,
        'fecha': fecha,
        'horaInicio': horaInicio,
        'horaFin': horaFin,
        'cuposTotales': cuposTotales,
        'cuposDisponibles': cuposDisponibles,
        'precio': precio,
        'vehiculo': vehiculo,
        'placa': placa,
        'puntoRecogida': puntoRecogida,
        'notas': notas,
        'estado': estado,
      };

  /// true si el viaje tiene coordenadas para dibujarlo en el mapa.
  bool get tieneCoordenadas =>
      !(origenLat == 0 && origenLng == 0) &&
      !(destinoLat == 0 && destinoLng == 0);

  /// true si el viaje aún no ha salido (fecha y hora de inicio en el futuro
  /// o el viaje sigue en curso).
  bool get vigente {
    if (estado == EstadoViaje.finalizado) return false;
    if (estado == EstadoViaje.enCurso) return true;
    final DateTime? salida = Fechas.combinar(fecha, horaFin);
    if (salida == null) return true;
    return salida.isAfter(DateTime.now());
  }

  bool get tieneCupos => cuposDisponibles > 0;

  /// Ruta resumida: "Girón → UTS".
  String get ruta => '$origen → $destino';

  /// Precio formateado en pesos: "$3.000" (RN-08).
  String get precioTexto => Formato.pesos(precio);

  /// Minutos desde medianoche de la hora de inicio (para ordenar y filtrar).
  int get minutoInicio => Fechas.minutos(horaInicio);
}

/// Solicitud de cupo que realiza un pasajero sobre un viaje.
class Solicitud {
  final String? id;
  final String viajeId;
  final String pasajeroId;
  final String conductorId;
  final String estado;
  final String conductorNombre;
  final String pasajeroNombre;
  final String pasajeroTelefono;
  final String origen;
  final String destino;
  final String fecha;
  final String horaInicio;
  final String horaFin;
  final int precio;
  final String viajeEstado;
  final bool calificada;
  final DateTime? creadoEn;
  // Punto donde el conductor recoge al pasajero.
  final String recogidaNombre;
  final double? recogidaLat;
  final double? recogidaLng;

  Solicitud({
    this.id,
    required this.viajeId,
    required this.pasajeroId,
    this.conductorId = '',
    this.estado = EstadoSolicitud.pendiente,
    this.conductorNombre = '',
    this.pasajeroNombre = '',
    this.pasajeroTelefono = '',
    this.origen = '',
    this.destino = '',
    this.fecha = '',
    this.horaInicio = '',
    this.horaFin = '',
    this.precio = 0,
    this.viajeEstado = EstadoViaje.activo,
    this.calificada = false,
    this.creadoEn,
    this.recogidaNombre = '',
    this.recogidaLat,
    this.recogidaLng,
  });

  factory Solicitud.fromMap(String id, Map<String, dynamic> mapa) {
    final Object? creado = mapa['creadoEn'];
    return Solicitud(
      id: id,
      viajeId: (mapa['viajeId'] as String?) ?? '',
      pasajeroId: (mapa['pasajeroId'] as String?) ?? '',
      conductorId: (mapa['conductorId'] as String?) ?? '',
      estado: (mapa['estado'] as String?) ?? EstadoSolicitud.pendiente,
      conductorNombre: (mapa['conductorNombre'] as String?) ?? '',
      pasajeroNombre: (mapa['pasajeroNombre'] as String?) ?? '',
      pasajeroTelefono: (mapa['pasajeroTelefono'] as String?) ?? '',
      origen: (mapa['origen'] as String?) ?? '',
      destino: (mapa['destino'] as String?) ?? '',
      fecha: (mapa['fecha'] as String?) ?? '',
      horaInicio: (mapa['horaInicio'] as String?) ?? '',
      horaFin: (mapa['horaFin'] as String?) ?? '',
      precio: _aInt(mapa['precio']),
      viajeEstado: (mapa['viajeEstado'] as String?) ?? EstadoViaje.activo,
      calificada: (mapa['calificada'] as bool?) ?? false,
      creadoEn: creado is Timestamp ? creado.toDate() : null,
      recogidaNombre: (mapa['recogidaNombre'] as String?) ?? '',
      recogidaLat: (mapa['recogidaLat'] as num?)?.toDouble(),
      recogidaLng: (mapa['recogidaLng'] as num?)?.toDouble(),
    );
  }

  bool get tieneRecogida => recogidaLat != null && recogidaLng != null;

  /// El pasajero puede calificar al conductor cuando el viaje terminó y su
  /// cupo estaba confirmado.
  bool get puedeCalificar =>
      estado == EstadoSolicitud.confirmada &&
      viajeEstado == EstadoViaje.finalizado &&
      !calificada;

  /// Precio formateado en pesos: "$3.000".
  String get precioTexto => Formato.pesos(precio);
}

/// Opinión que deja un pasajero al calificar a un conductor.
class Resena {
  final int estrellas;
  final String comentario;
  final DateTime? fecha;

  const Resena({required this.estrellas, this.comentario = '', this.fecha});

  factory Resena.fromMap(Map<String, dynamic> mapa) {
    final Object? creado = mapa['creadoEn'];
    return Resena(
      estrellas: _aInt(mapa['estrellas']).clamp(1, 5).toInt(),
      comentario: ((mapa['comentario'] as String?) ?? '').trim(),
      fecha: creado is Timestamp ? creado.toDate() : null,
    );
  }
}

/// Formatos de números para la interfaz.
class Formato {
  const Formato._();

  /// 3000 -> "$3.000" (separador de miles con punto, RN-08).
  static String pesos(int valor) {
    final String digitos = valor.abs().toString();
    final StringBuffer sb = StringBuffer();
    for (int i = 0; i < digitos.length; i++) {
      if (i > 0 && (digitos.length - i) % 3 == 0) sb.write('.');
      sb.write(digitos[i]);
    }
    return '${valor < 0 ? '-' : ''}\$$sb';
  }

  /// 1.234 km -> "1.2 km" / 0.4 km -> "400 m"
  static String distancia(double km) =>
      km >= 1 ? '${km.toStringAsFixed(1)} km' : '${(km * 1000).round()} m';
}

/// Utilidades de formato de fecha y hora (sin dependencias externas).
class Fechas {
  const Fechas._();

  static const List<String> _meses = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
    'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
  ];

  /// "28 de agosto de 2025"
  static String larga(String iso) {
    final DateTime? f = DateTime.tryParse(iso);
    if (f == null) return iso;
    return '${f.day} de ${_meses[f.month - 1]} de ${f.year}';
  }

  /// "2025-08-28"
  static String corta(DateTime f) =>
      '${f.year}-${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';

  /// "6:30 AM"
  static String hora(String hhmm) {
    final List<String> partes = hhmm.split(':');
    if (partes.length < 2) return hhmm;
    final int h = int.tryParse(partes[0]) ?? 0;
    final int m = int.tryParse(partes[1]) ?? 0;
    final int h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
  }

  /// "6:00 AM – 7:00 AM"
  static String rango(String inicio, String fin) =>
      '${hora(inicio)} – ${hora(fin)}';

  /// "06:30" -> 390
  static int minutos(String hhmm) {
    final List<String> partes = hhmm.split(':');
    if (partes.length < 2) return 0;
    return (int.tryParse(partes[0]) ?? 0) * 60 + (int.tryParse(partes[1]) ?? 0);
  }

  /// Une "2025-08-28" y "06:30" en un DateTime.
  static DateTime? combinar(String fechaIso, String hhmm) {
    final DateTime? f = DateTime.tryParse(fechaIso);
    if (f == null) return null;
    final int m = minutos(hhmm);
    return DateTime(f.year, f.month, f.day, m ~/ 60, m % 60);
  }
}
