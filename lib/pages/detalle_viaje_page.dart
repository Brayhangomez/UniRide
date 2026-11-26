// Pantalla "DETALLE DEL viaje": conductor, datos del recorrido y botón
// SOLICITAR CUPO. Al solicitar, el cupo se descuenta y queda registrado.

import 'dart:async';

import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/uniride_widgets.dart';
import 'ruta_mapa_page.dart';
import 'selector_ubicacion_page.dart';

class DetalleViajePage extends StatefulWidget {
  const DetalleViajePage({
    super.key,
    required this.viaje,
    required this.usuario,
  });

  final Viaje viaje;
  final Usuario usuario;

  @override
  State<DetalleViajePage> createState() => _DetalleViajePageState();
}

class _DetalleViajePageState extends State<DetalleViajePage> {
  bool _enviando = false;
  late Viaje _viaje;
  Solicitud? _miSolicitud;
  StreamSubscription<Viaje?>? _subViaje;
  StreamSubscription<Solicitud?>? _subSolicitud;

  @override
  void initState() {
    super.initState();
    _viaje = widget.viaje;
    final DatabaseHelper db = DatabaseHelper.instancia;
    // Cupos, estado y solicitud se actualizan en TIEMPO REAL.
    if (_viaje.id != null) {
      _subViaje = db.viajeStream(_viaje.id!).listen((Viaje? v) {
        if (v != null && mounted) setState(() => _viaje = v);
      });
      if (widget.usuario.id != null) {
        _subSolicitud = db
            .solicitudStream(_viaje.id!, widget.usuario.id!)
            .listen((Solicitud? s) {
          if (mounted) setState(() => _miSolicitud = s);
        });
      }
    }
  }

  @override
  void dispose() {
    _subViaje?.cancel();
    _subSolicitud?.cancel();
    super.dispose();
  }

  bool get _esMiViaje => widget.usuario.id == _viaje.conductorId;

  bool get _yaSolicitado =>
      _miSolicitud != null && EstadoSolicitud.ocupaCupo(_miSolicitud!.estado);

  /// Texto y disponibilidad del botón principal (RF-37).
  String get _textoBoton {
    if (_esMiViaje) return 'GESTIONAR VIAJE EN EL MAPA';
    if (_yaSolicitado) {
      return 'CUPO ${EstadoSolicitud.etiqueta(_miSolicitud!.estado).toUpperCase()}';
    }
    if (_miSolicitud?.estado == EstadoSolicitud.rechazada) return 'SOLICITUD RECHAZADA';
    if (_viaje.estado != EstadoViaje.activo) return 'VIAJE ${EstadoViaje.etiqueta(_viaje.estado).toUpperCase()}';
    if (!_viaje.tieneCupos) return 'SIN CUPOS DISPONIBLES';
    return 'SOLICITAR CUPO';
  }

  VoidCallback? get _accionBoton {
    if (_esMiViaje) return _verRutaEnMapa;
    if (_enviando || _yaSolicitado) return null;
    if (_miSolicitud?.estado == EstadoSolicitud.rechazada) return null;
    if (_viaje.estado != EstadoViaje.activo || !_viaje.tieneCupos) return null;
    if (widget.usuario.rol != Rol.pasajero) return null;
    return _solicitarCupo;
  }

  Future<void> _solicitarCupo() async {
    if (widget.usuario.rol != Rol.pasajero) {
      _mensaje('Solo los pasajeros pueden solicitar cupo');
      return;
    }
    if (kExigirCorreoVerificado && !widget.usuario.verificado) {
      _mensaje('Verifica tu correo institucional (Perfil) para solicitar cupos');
      return;
    }
    if (_viaje.cuposDisponibles <= 0) {
      _mensaje('Este viaje ya no tiene cupos disponibles');
      return;
    }

    // El pasajero marca en el mapa dónde lo debe recoger el conductor.
    final Lugar? recogida = await Navigator.of(context).push<Lugar>(
      MaterialPageRoute<Lugar>(
        builder: (_) => SelectorUbicacionPage(
          titulo: '¿Dónde te recogemos?',
          inicial: Lugar(
            nombre: _viaje.puntoRecogida,
            lat: _viaje.origenLat,
            lng: _viaje.origenLng,
          ),
        ),
      ),
    );
    if (recogida == null || !mounted) {
      if (mounted) _mensaje('Marca tu punto de recogida para solicitar el cupo');
      return;
    }

    setState(() => _enviando = true);
    ResultadoSolicitud resultado;
    try {
      // solicitarCupo valida los cupos y los descuenta en una sola transacción.
      resultado = await DatabaseHelper.instancia
          .solicitarCupo(_viaje, widget.usuario, recogida: recogida);
    } catch (_) {
      if (!mounted) return;
      setState(() => _enviando = false);
      _mensaje('No se pudo solicitar el cupo. Revisa tu conexión');
      return;
    }

    if (!mounted) return;
    setState(() => _enviando = false);

    switch (resultado) {
      case ResultadoSolicitud.duplicada:
        _mensaje('Ya solicitaste un cupo en este viaje');
        return;
      case ResultadoSolicitud.sinCupos:
        _mensaje('Este viaje ya no tiene cupos disponibles');
        return;
      case ResultadoSolicitud.noDisponible:
        _mensaje('Este viaje ya no está disponible');
        return;
      case ResultadoSolicitud.ok:
        _mensaje('¡Cupo solicitado! Te avisaremos cuando el conductor confirme');
        Navigator.of(context).pop(true);
    }
  }

  void _mensaje(String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  void _verRutaEnMapa() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RutaMapaPage(viaje: _viaje, usuario: widget.usuario),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Viaje v = _viaje;

    return Scaffold(
      backgroundColor: UniColors.azul,
      body: Column(
        children: [
          // Encabezado azul marino con el título de la pantalla.
          EncabezadoNavy(
            titulo: 'DETALLE DEL VIAJE',
            icono: Icons.route_rounded,
            onAtras: () => Navigator.of(context).maybePop(),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
              children: [
                // Tarjeta del conductor.
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: UniColors.blanco,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1A000000),
                        blurRadius: 12,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      AvatarUsuario(
                        iniciales: v.conductorNombre.isEmpty
                            ? '?'
                            : v.conductorNombre.substring(0, 1).toUpperCase(),
                        radio: 26,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              v.conductorNombre,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: UniColors.texto,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 10,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.star_rounded,
                                        color: UniColors.amarillo, size: 17),
                                    const SizedBox(width: 3),
                                    Text(
                                      v.calificacion.toStringAsFixed(1),
                                      style: const TextStyle(
                                        color: UniColors.texto,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                if (v.verificado)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: UniColors.verde
                                          .withValues(alpha: 0.13),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.verified_rounded,
                                            color: UniColors.verde, size: 13),
                                        SizedBox(width: 4),
                                        Text(
                                          'Usuario verificado',
                                          style: TextStyle(
                                            color: UniColors.verde,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Datos del recorrido.
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: UniColors.blanco,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FilaInfo(
                        icono: Icons.timeline_rounded,
                        texto: 'Salida: ${v.ruta} | ${Fechas.hora(v.horaInicio)} | '
                            '${v.cuposDisponibles} cupos | ${v.precioTexto}',
                      ),
                      const SizedBox(height: 12),
                      _FilaInfo(
                        icono: Icons.directions_car_filled_rounded,
                        texto: '${v.vehiculo} — Placa: ${v.placa}',
                      ),
                      const SizedBox(height: 12),
                      _FilaInfo(
                        icono: Icons.place_rounded,
                        texto: 'Punto de recogida: ${v.puntoRecogida}',
                      ),
                      const SizedBox(height: 12),
                      _FilaInfo(
                        icono: Icons.calendar_month_rounded,
                        texto: 'Fecha: ${Fechas.larga(v.fecha)} · '
                            '${Fechas.rango(v.horaInicio, v.horaFin)}',
                      ),
                      if (v.notas.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _FilaInfo(icono: Icons.info_outline_rounded, texto: v.notas),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Opiniones de pasajeros que ya viajaron con este conductor.
                if (v.conductorId.isNotEmpty) ...[
                  ResenasConductor(conductorId: v.conductorId),
                  const SizedBox(height: 18),
                ],

                OutlinedButton.icon(
                  onPressed: _verRutaEnMapa,
                  icon: Icon(v.estado == EstadoViaje.enCurso
                      ? Icons.directions_car_rounded
                      : Icons.map_outlined),
                  label: Text(v.estado == EstadoViaje.enCurso
                      ? 'VER CONDUCTOR EN TIEMPO REAL'
                      : 'VER RUTA EN EL MAPA'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: UniColors.blanco,
                    side: const BorderSide(color: UniColors.blanco),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    textStyle: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 12),

                // Botón de acción.
                BotonUniRide(
                  texto: _textoBoton,
                  icono: _esMiViaje
                      ? Icons.map_rounded
                      : Icons.event_available_rounded,
                  cargando: _enviando,
                  onPressed: _accionBoton,
                ),
                const SizedBox(height: 12),
                Text(
                  'Al solicitar un cupo, el conductor ve tu solicitud al instante '
                  'y la confirma. El estado aparece en Mis viajes.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: UniColors.blanco.withValues(alpha: 0.75),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila con icono dentro de la tarjeta de información.
class _FilaInfo extends StatelessWidget {
  const _FilaInfo({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 18, color: UniColors.azul),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(
              color: UniColors.texto,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
