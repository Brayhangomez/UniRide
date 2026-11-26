// Capa de datos de UniRide sobre Firebase.
//
//  * Firebase Authentication: registro e inicio de sesión con correo
//    institucional (@uts.edu.co) y verificación del correo.
//  * Cloud Firestore: base de datos en la nube y en TIEMPO REAL. Todas las
//    pantallas escuchan los cambios con streams (snapshots), así lo que publica
//    un conductor aparece al instante en el celular de los pasajeros.
//
// Colecciones:
//   usuarios/{uid}                        datos del estudiante y su vehículo
//   viajes/{viajeId}                      rutas publicadas por los conductores
//   solicitudes/{viajeId_pasajeroId}      cupos solicitados por los pasajeros
//   calificaciones/{solicitudId}          calificación del pasajero al conductor
//
// Se usan solo consultas con un filtro de igualdad (sin índices compuestos),
// el orden y los demás filtros se aplican en el celular.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/models.dart';

/// Error con un mensaje legible para mostrar en un SnackBar (RNF-05).
class ErrorUniRide implements Exception {
  const ErrorUniRide(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Resultado de solicitar un cupo.
enum ResultadoSolicitud { ok, duplicada, sinCupos, noDisponible }

/// Clase de acceso a los datos de UniRide (Firebase).
class DatabaseHelper {
  DatabaseHelper();

  static const String colUsuarios = 'usuarios';
  static const String colViajes = 'viajes';
  static const String colSolicitudes = 'solicitudes';
  static const String colCalificaciones = 'calificaciones';

  /// Instancia compartida por todas las pantallas.
  static DatabaseHelper instancia = DatabaseHelper();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _usuarios =>
      _db.collection(colUsuarios);
  CollectionReference<Map<String, dynamic>> get _viajes =>
      _db.collection(colViajes);
  CollectionReference<Map<String, dynamic>> get _solicitudes =>
      _db.collection(colSolicitudes);

  // ------------------------------------------------------------------
  // AUTENTICACIÓN
  // ------------------------------------------------------------------

  /// Traduce los códigos de Firebase Auth a mensajes en español.
  static String mensajeAuth(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Ese correo ya tiene una cuenta registrada';
      case 'invalid-email':
        return 'El correo no es válido';
      case 'weak-password':
        return 'La contraseña debe tener al menos 6 caracteres';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Correo o contraseña incorrectos';
      case 'too-many-requests':
        return 'Demasiados intentos. Espera un momento e inténtalo de nuevo';
      case 'network-request-failed':
        return 'Sin conexión a internet. Revisa tu red';
      case 'user-disabled':
        return 'Esta cuenta fue deshabilitada';
      case 'operation-not-allowed':
        return 'El inicio de sesión con correo no está habilitado en Firebase';
      default:
        return 'No fue posible completar la operación. Inténtalo de nuevo';
    }
  }

  /// Registra un estudiante: crea la cuenta en Firebase Auth, envía el correo
  /// de verificación a su buzón institucional y guarda su perfil en Firestore.
  Future<Usuario> registrar({
    required String nombre,
    required String correo,
    required String clave,
    required Rol rol,
    String telefono = '',
    Vehiculo vehiculo = const Vehiculo(),
  }) async {
    final String correoNorm = correo.trim().toLowerCase();
    if (!esCorreoInstitucional(correoNorm)) {
      throw const ErrorUniRide(
          'Solo se permiten correos institucionales $kDominioInstitucional');
    }
    try {
      final UserCredential cred = await _auth.createUserWithEmailAndPassword(
        email: correoNorm,
        password: clave,
      );
      final User user = cred.user!;
      await user.updateDisplayName(nombre);
      try {
        await user.sendEmailVerification();
      } catch (_) {
        // Si falla el envío, el usuario lo puede reenviar desde su perfil.
      }

      final Usuario usuario = Usuario(
        id: user.uid,
        nombre: nombre,
        correo: correoNorm,
        rol: rol,
        telefono: telefono,
        vehiculo: vehiculo,
      );
      try {
        await _usuarios.doc(user.uid).set(<String, dynamic>{
          ...usuario.toMap(),
          'creadoEn': FieldValue.serverTimestamp(),
        });
      } on FirebaseException catch (_) {
        // Si el perfil no se pudo guardar, se borra la cuenta recién creada
        // para que el estudiante pueda registrarse de nuevo con el mismo correo.
        try {
          await user.delete();
        } catch (_) {}
        throw const ErrorUniRide(
            'No se pudo guardar tu perfil. Inténtalo de nuevo en unos minutos');
      }
      return usuario;
    } on FirebaseAuthException catch (e) {
      throw ErrorUniRide(mensajeAuth(e));
    }
  }

  /// Inicia sesión y devuelve el perfil del usuario.
  Future<Usuario> iniciarSesion(String correo, String clave) async {
    final String correoNorm = correo.trim().toLowerCase();
    if (!esCorreoInstitucional(correoNorm)) {
      throw const ErrorUniRide(
          'Usa tu correo institucional $kDominioInstitucional');
    }
    try {
      await _auth.signInWithEmailAndPassword(
          email: correoNorm, password: clave);
    } on FirebaseAuthException catch (e) {
      throw ErrorUniRide(mensajeAuth(e));
    }
    final Usuario? usuario = await usuarioActual();
    if (usuario == null) {
      throw const ErrorUniRide('No se encontró el perfil del usuario');
    }
    return usuario;
  }

  /// Usuario con sesión abierta (la sesión se conserva al cerrar la app).
  /// Además sincroniza el estado de verificación del correo.
  Future<Usuario?> usuarioActual() async {
    final User? user = _auth.currentUser;
    if (user == null) return null;
    try {
      await user.reload();
    } catch (_) {
      // Sin internet se usa la información en caché.
    }
    final User actual = _auth.currentUser ?? user;
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _usuarios.doc(actual.uid).get();

    if (!doc.exists || doc.data() == null) {
      // Perfil incompleto (por ejemplo, se cortó el internet al registrarse).
      final Usuario nuevo = Usuario(
        id: actual.uid,
        nombre: actual.displayName ?? (actual.email ?? '').split('@').first,
        correo: actual.email ?? '',
        rol: Rol.pasajero,
        verificado: actual.emailVerified,
      );
      await _usuarios.doc(actual.uid).set(<String, dynamic>{
        ...nuevo.toMap(),
        'creadoEn': FieldValue.serverTimestamp(),
      });
      return nuevo;
    }

    Usuario usuario = Usuario.fromMap(doc.id, doc.data()!);
    if (actual.emailVerified && !usuario.verificado) {
      await _usuarios.doc(actual.uid).update(<String, dynamic>{'verificado': true});
      usuario = usuario.copyWith(verificado: true);
    }
    return usuario;
  }

  /// Escucha el perfil de un usuario en tiempo real.
  Stream<Usuario?> usuarioStream(String uid) => _usuarios
      .doc(uid)
      .snapshots()
      .map((DocumentSnapshot<Map<String, dynamic>> d) =>
          d.exists && d.data() != null ? Usuario.fromMap(d.id, d.data()!) : null);

  /// Reenvía el enlace de verificación al correo institucional.
  Future<void> reenviarVerificacion() async {
    final User? user = _auth.currentUser;
    if (user == null) return;
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw ErrorUniRide(mensajeAuth(e));
    }
  }

  /// Comprueba si el usuario ya abrió el enlace de verificación.
  Future<bool> comprobarVerificacion() async {
    final Usuario? u = await usuarioActual();
    return u?.verificado ?? false;
  }

  /// Envía un correo para restablecer la contraseña.
  Future<void> recuperarClave(String correo) async {
    final String correoNorm = correo.trim().toLowerCase();
    if (!esCorreoInstitucional(correoNorm)) {
      throw const ErrorUniRide(
          'Escribe tu correo institucional $kDominioInstitucional');
    }
    try {
      await _auth.sendPasswordResetEmail(email: correoNorm);
    } on FirebaseAuthException catch (e) {
      throw ErrorUniRide(mensajeAuth(e));
    }
  }

  Future<void> cerrarSesion() => _auth.signOut();

  /// Registra o actualiza el vehículo del conductor.
  Future<void> actualizarVehiculo(String uid, Vehiculo vehiculo) =>
      _usuarios.doc(uid).update(<String, dynamic>{'vehiculo': vehiculo.toMap()});

  // ------------------------------------------------------------------
  // VIAJES
  // ------------------------------------------------------------------

  List<Viaje> _ordenar(List<Viaje> viajes) {
    viajes.sort((Viaje a, Viaje b) {
      final int f = a.fecha.compareTo(b.fecha);
      return f != 0 ? f : a.minutoInicio.compareTo(b.minutoInicio);
    });
    return viajes;
  }

  List<Viaje> _aViajes(QuerySnapshot<Map<String, dynamic>> q) => _ordenar(q
      .docs
      .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
          Viaje.fromMap(d.id, d.data()))
      .toList());

  /// Viajes en tiempo real. Se puede filtrar por fecha o por conductor.
  Stream<List<Viaje>> viajesStream({String? fecha, String? conductorId}) {
    Query<Map<String, dynamic>> q = _viajes;
    if (conductorId != null) {
      q = q.where('conductorId', isEqualTo: conductorId);
    } else if (fecha != null) {
      q = q.where('fecha', isEqualTo: fecha);
    }
    return q.snapshots().map(_aViajes);
  }

  /// Un viaje en tiempo real (cupos, estado y ubicación del conductor).
  Stream<Viaje?> viajeStream(String id) => _viajes.doc(id).snapshots().map(
      (DocumentSnapshot<Map<String, dynamic>> d) =>
          d.exists && d.data() != null ? Viaje.fromMap(d.id, d.data()!) : null);

  /// Publica un viaje nuevo y devuelve su id.
  Future<String> publicarViaje(Viaje viaje) async {
    final DocumentReference<Map<String, dynamic>> ref =
        await _viajes.add(<String, dynamic>{
      ...viaje.toMap(),
      'creadoEn': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Elimina una ruta. Solo se permite si no tiene pasajeros (RN-07).
  Future<void> eliminarViaje(String viajeId) async {
    final QuerySnapshot<Map<String, dynamic>> q =
        await _solicitudes.where('viajeId', isEqualTo: viajeId).get();
    final bool tienePasajeros = q.docs.any(
        (QueryDocumentSnapshot<Map<String, dynamic>> d) =>
            EstadoSolicitud.ocupaCupo((d.data()['estado'] as String?) ?? ''));
    if (tienePasajeros) {
      throw const ErrorUniRide(
          'No puedes eliminar una ruta que ya tiene pasajeros. '
          'Rechaza o espera a que cancelen sus cupos.');
    }
    final WriteBatch batch = _db.batch();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> d in q.docs) {
      batch.delete(d.reference);
    }
    batch.delete(_viajes.doc(viajeId));
    await batch.commit();
  }

  /// Cambia el estado del viaje y lo replica en sus solicitudes.
  Future<void> _cambiarEstadoViaje(String viajeId, String estado) async {
    final QuerySnapshot<Map<String, dynamic>> q =
        await _solicitudes.where('viajeId', isEqualTo: viajeId).get();
    final WriteBatch batch = _db.batch();
    final Map<String, dynamic> datosViaje = <String, dynamic>{'estado': estado};
    if (estado == EstadoViaje.finalizado) {
      datosViaje['conductorLat'] = FieldValue.delete();
      datosViaje['conductorLng'] = FieldValue.delete();
    }
    batch.update(_viajes.doc(viajeId), datosViaje);
    for (final QueryDocumentSnapshot<Map<String, dynamic>> d in q.docs) {
      batch.update(d.reference, <String, dynamic>{'viajeEstado': estado});
    }
    await batch.commit();
  }

  /// El conductor inicia el recorrido (se empieza a compartir su ubicación).
  Future<void> iniciarViaje(String viajeId) =>
      _cambiarEstadoViaje(viajeId, EstadoViaje.enCurso);

  /// El conductor termina el recorrido (los pasajeros pueden calificarlo).
  Future<void> finalizarViaje(String viajeId) =>
      _cambiarEstadoViaje(viajeId, EstadoViaje.finalizado);

  /// Publica la ubicación actual del conductor (seguimiento en tiempo real).
  Future<void> actualizarUbicacionConductor(
      String viajeId, double lat, double lng) {
    return _viajes.doc(viajeId).update(<String, dynamic>{
      'conductorLat': lat,
      'conductorLng': lng,
      'ubicacionActualizada': FieldValue.serverTimestamp(),
    });
  }

  // ------------------------------------------------------------------
  // SOLICITUDES
  // ------------------------------------------------------------------

  static String idSolicitud(String viajeId, String pasajeroId) =>
      '${viajeId}_$pasajeroId';

  /// Registra la solicitud de cupo y descuenta el cupo en una transacción,
  /// así dos pasajeros no pueden tomar el último cupo (RN-04, RN-05).
  /// [recogida] es el punto del mapa donde el conductor recoge al pasajero.
  Future<ResultadoSolicitud> solicitarCupo(Viaje viaje, Usuario pasajero,
      {Lugar? recogida}) {
    final DocumentReference<Map<String, dynamic>> refViaje =
        _viajes.doc(viaje.id);
    final DocumentReference<Map<String, dynamic>> refSolicitud =
        _solicitudes.doc(idSolicitud(viaje.id!, pasajero.id!));

    return _db.runTransaction<ResultadoSolicitud>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> v = await tx.get(refViaje);
      final DocumentSnapshot<Map<String, dynamic>> s =
          await tx.get(refSolicitud);

      if (!v.exists || v.data() == null) return ResultadoSolicitud.noDisponible;
      final Viaje actual = Viaje.fromMap(v.id, v.data()!);
      if (actual.estado != EstadoViaje.activo) {
        return ResultadoSolicitud.noDisponible;
      }
      if (s.exists &&
          EstadoSolicitud.ocupaCupo((s.data()?['estado'] as String?) ?? '')) {
        return ResultadoSolicitud.duplicada;
      }
      if (s.exists &&
          (s.data()?['estado'] as String?) == EstadoSolicitud.rechazada) {
        return ResultadoSolicitud.noDisponible;
      }
      if (actual.cuposDisponibles <= 0) return ResultadoSolicitud.sinCupos;

      tx.set(refSolicitud, <String, dynamic>{
        'viajeId': actual.id,
        'pasajeroId': pasajero.id,
        'pasajeroNombre': pasajero.nombre,
        'pasajeroTelefono': pasajero.telefono,
        'conductorId': actual.conductorId,
        'conductorNombre': actual.conductorNombre,
        'origen': actual.origen,
        'destino': actual.destino,
        'fecha': actual.fecha,
        'horaInicio': actual.horaInicio,
        'horaFin': actual.horaFin,
        'precio': actual.precio,
        'viajeEstado': actual.estado,
        'estado': EstadoSolicitud.pendiente,
        'calificada': false,
        'recogidaNombre': recogida?.nombre ?? actual.puntoRecogida,
        'recogidaLat': recogida?.lat ?? actual.origenLat,
        'recogidaLng': recogida?.lng ?? actual.origenLng,
        'creadoEn': FieldValue.serverTimestamp(),
      });
      tx.update(refViaje, <String, dynamic>{
        'cuposDisponibles': actual.cuposDisponibles - 1,
      });
      return ResultadoSolicitud.ok;
    });
  }

  List<Solicitud> _aSolicitudes(QuerySnapshot<Map<String, dynamic>> q) {
    final List<Solicitud> lista = q.docs
        .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
            Solicitud.fromMap(d.id, d.data()))
        .toList();
    // Las más recientes primero.
    lista.sort((Solicitud a, Solicitud b) {
      final DateTime fa = a.creadoEn ?? DateTime.now();
      final DateTime fb = b.creadoEn ?? DateTime.now();
      return fb.compareTo(fa);
    });
    return lista;
  }

  /// Solicitudes hechas por un pasajero (historial), en tiempo real.
  Stream<List<Solicitud>> solicitudesDelPasajero(String pasajeroId) =>
      _solicitudes
          .where('pasajeroId', isEqualTo: pasajeroId)
          .snapshots()
          .map(_aSolicitudes);

  /// Solicitudes recibidas por un conductor sobre sus viajes, en tiempo real.
  Stream<List<Solicitud>> solicitudesDelConductor(String conductorId) =>
      _solicitudes
          .where('conductorId', isEqualTo: conductorId)
          .snapshots()
          .map(_aSolicitudes);

  /// Opiniones que los pasajeros dejaron a un conductor, de la más reciente
  /// a la más antigua, en tiempo real.
  Stream<List<Resena>> resenasDelConductor(String conductorId) => _db
          .collection(colCalificaciones)
          .where('conductorId', isEqualTo: conductorId)
          .snapshots()
          .map((QuerySnapshot<Map<String, dynamic>> q) {
        final List<Resena> lista = q.docs
            .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
                Resena.fromMap(d.data()))
            .toList();
        final DateTime antiguo = DateTime(2000);
        lista.sort((Resena a, Resena b) =>
            (b.fecha ?? antiguo).compareTo(a.fecha ?? antiguo));
        return lista;
      });

  /// Solicitudes de un viaje (puntos de recogida en el mapa del conductor).
  Stream<List<Solicitud>> solicitudesDelViaje(String viajeId) => _solicitudes
      .where('viajeId', isEqualTo: viajeId)
      .snapshots()
      .map(_aSolicitudes);

  /// Solicitud del pasajero sobre un viaje (para el botón del detalle).
  Stream<Solicitud?> solicitudStream(String viajeId, String pasajeroId) =>
      _solicitudes.doc(idSolicitud(viajeId, pasajeroId)).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> d) => d.exists &&
                  d.data() != null
              ? Solicitud.fromMap(d.id, d.data()!)
              : null);

  /// El conductor confirma o rechaza una solicitud pendiente.
  /// Al rechazarla el cupo vuelve a quedar disponible.
  Future<void> responderSolicitud(Solicitud solicitud, String estado) {
    final DocumentReference<Map<String, dynamic>> refSol =
        _solicitudes.doc(solicitud.id);
    final DocumentReference<Map<String, dynamic>> refViaje =
        _viajes.doc(solicitud.viajeId);
    return _db.runTransaction<void>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> s = await tx.get(refSol);
      final DocumentSnapshot<Map<String, dynamic>> v = await tx.get(refViaje);
      if (!s.exists) return;
      final String anterior = (s.data()?['estado'] as String?) ?? '';
      if (anterior != EstadoSolicitud.pendiente) return;

      if (estado == EstadoSolicitud.rechazada && v.exists && v.data() != null) {
        final Viaje viaje = Viaje.fromMap(v.id, v.data()!);
        if (viaje.cuposDisponibles < viaje.cuposTotales) {
          tx.update(refViaje, <String, dynamic>{
            'cuposDisponibles': viaje.cuposDisponibles + 1,
          });
        }
      }
      tx.update(refSol, <String, dynamic>{
        'estado': estado,
        'respondidaEn': FieldValue.serverTimestamp(),
      });
    });
  }

  /// El pasajero cancela su cupo: queda como "cancelada" en el historial y
  /// el cupo vuelve a estar disponible (RF-41, RN-06).
  Future<void> cancelarSolicitud(Solicitud solicitud) {
    final DocumentReference<Map<String, dynamic>> refSol =
        _solicitudes.doc(solicitud.id);
    final DocumentReference<Map<String, dynamic>> refViaje =
        _viajes.doc(solicitud.viajeId);
    return _db.runTransaction<void>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> s = await tx.get(refSol);
      final DocumentSnapshot<Map<String, dynamic>> v = await tx.get(refViaje);
      if (!s.exists) return;
      final String estado = (s.data()?['estado'] as String?) ?? '';
      if (!EstadoSolicitud.ocupaCupo(estado)) return;

      if (v.exists && v.data() != null) {
        final Viaje viaje = Viaje.fromMap(v.id, v.data()!);
        if (viaje.estado != EstadoViaje.activo) {
          throw const ErrorUniRide(
              'El viaje ya comenzó, no se puede cancelar el cupo');
        }
        if (viaje.cuposDisponibles < viaje.cuposTotales) {
          tx.update(refViaje, <String, dynamic>{
            'cuposDisponibles': viaje.cuposDisponibles + 1,
          });
        }
      }
      tx.update(refSol, <String, dynamic>{
        'estado': EstadoSolicitud.cancelada,
        'canceladaEn': FieldValue.serverTimestamp(),
      });
    });
  }

  // ------------------------------------------------------------------
  // CALIFICACIONES
  // ------------------------------------------------------------------

  /// El pasajero califica al conductor (1 a 5 estrellas) al terminar el viaje.
  /// Se recalcula el promedio del conductor.
  Future<void> calificarConductor(
      Solicitud solicitud, int estrellas, String comentario) async {
    final DocumentReference<Map<String, dynamic>> refCond =
        _usuarios.doc(solicitud.conductorId);
    final DocumentReference<Map<String, dynamic>> refSol =
        _solicitudes.doc(solicitud.id);
    final DocumentReference<Map<String, dynamic>> refCal =
        _db.collection(colCalificaciones).doc(solicitud.id);

    final double nuevoPromedio =
        await _db.runTransaction<double>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> c = await tx.get(refCond);
      final DocumentSnapshot<Map<String, dynamic>> s = await tx.get(refSol);
      if ((s.data()?['calificada'] as bool?) ?? false) {
        throw const ErrorUniRide('Ya calificaste este viaje');
      }
      final int n = ((c.data()?['numCalificaciones'] as num?) ?? 0).toInt();
      final double actual =
          ((c.data()?['calificacion'] as num?) ?? 5.0).toDouble();
      final double promedio =
          n == 0 ? estrellas.toDouble() : (actual * n + estrellas) / (n + 1);

      tx.set(refCal, <String, dynamic>{
        'viajeId': solicitud.viajeId,
        'conductorId': solicitud.conductorId,
        'pasajeroId': solicitud.pasajeroId,
        'estrellas': estrellas,
        'comentario': comentario,
        'creadoEn': FieldValue.serverTimestamp(),
      });
      tx.update(refCond, <String, dynamic>{
        'calificacion': promedio,
        'numCalificaciones': n + 1,
      });
      tx.update(refSol, <String, dynamic>{'calificada': true});
      return promedio;
    });

    // Se actualiza la calificación que muestran las rutas del conductor.
    final QuerySnapshot<Map<String, dynamic>> rutas = await _viajes
        .where('conductorId', isEqualTo: solicitud.conductorId)
        .get();
    final WriteBatch batch = _db.batch();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> d in rutas.docs) {
      batch.update(d.reference, <String, dynamic>{'calificacion': nuevoPromedio});
    }
    await batch.commit();
  }
}
