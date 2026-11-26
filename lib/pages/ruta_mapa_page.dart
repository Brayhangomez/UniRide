// Mapa del viaje con Google Maps (S6-S8):
//  * Dibuja origen, destino y el recorrido calculado.
//  * Muestra la ubicación actual del usuario.
//  * Seguimiento EN TIEMPO REAL: cuando el conductor inicia el viaje, su
//    celular publica la ubicación en Firestore y los pasajeros ven el carro
//    moverse en el mapa.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../services/ubicacion_service.dart';
import '../theme/app_theme.dart';
import '../widgets/uniride_widgets.dart';

class RutaMapaPage extends StatefulWidget {
  const RutaMapaPage({super.key, required this.viaje, this.usuario});

  final Viaje viaje;

  /// Usuario que abre el mapa. Si es el conductor del viaje, puede iniciar
  /// y finalizar el recorrido y comparte su ubicación.
  final Usuario? usuario;

  @override
  State<RutaMapaPage> createState() => _RutaMapaPageState();
}

class _RutaMapaPageState extends State<RutaMapaPage> {
  final DatabaseHelper _db = DatabaseHelper.instancia;

  late Viaje _viaje;
  RutaCalculada? _ruta;
  bool _cargandoRuta = true;
  bool _miUbicacion = false;
  bool _procesando = false;
  bool _seguirConductor = true;
  GoogleMapController? _mapa;

  StreamSubscription<Viaje?>? _subViaje;
  StreamSubscription<LatLng>? _subGps;
  StreamSubscription<List<Solicitud>>? _subParadas;

  /// Pasajeros a recoger (el conductor ve todos; el pasajero solo el suyo).
  List<Solicitud> _paradas = <Solicitud>[];
  String _firmaParadas = '';

  bool get _soyConductor =>
      widget.usuario != null && widget.usuario!.id == _viaje.conductorId;

  @override
  void initState() {
    super.initState();
    _viaje = widget.viaje;
    _cargarRuta();
    UbicacionService.tienePermiso().then((bool ok) {
      if (mounted) setState(() => _miUbicacion = ok);
    });
    if (_viaje.id != null) {
      _subViaje = _db.viajeStream(_viaje.id!).listen(_alCambiarViaje);
      _subParadas =
          _db.solicitudesDelViaje(_viaje.id!).listen(_alCambiarParadas);
    }
  }

  @override
  void dispose() {
    _subViaje?.cancel();
    _subGps?.cancel();
    _subParadas?.cancel();
    super.dispose();
  }

  void _alCambiarViaje(Viaje? v) {
    if (v == null || !mounted) return;
    setState(() => _viaje = v);
    if (_soyConductor && v.estado == EstadoViaje.enCurso) {
      _empezarATransmitir();
    } else {
      _subGps?.cancel();
      _subGps = null;
    }
    // El pasajero sigue el carro del conductor.
    if (!_soyConductor &&
        _seguirConductor &&
        v.estado == EstadoViaje.enCurso &&
        v.conductorLat != null &&
        v.conductorLng != null) {
      _mapa?.animateCamera(
          CameraUpdate.newLatLng(LatLng(v.conductorLat!, v.conductorLng!)));
    }
  }

  /// Llegan (en tiempo real) los puntos de recogida de los pasajeros.
  void _alCambiarParadas(List<Solicitud> lista) {
    if (!mounted) return;
    final String uid = widget.usuario?.id ?? '';
    final List<Solicitud> visibles = lista
        .where((Solicitud s) =>
            EstadoSolicitud.ocupaCupo(s.estado) &&
            s.tieneRecogida &&
            (_soyConductor || s.pasajeroId == uid))
        .toList();
    // Se ordenan por cercanía al origen para que la ruta tenga sentido.
    visibles.sort((Solicitud a, Solicitud b) => distanciaEntreKm(
            _viaje.origenLat, _viaje.origenLng, a.recogidaLat!, a.recogidaLng!)
        .compareTo(distanciaEntreKm(_viaje.origenLat, _viaje.origenLng,
            b.recogidaLat!, b.recogidaLng!)));
    final String firma = visibles
        .map((Solicitud s) => '${s.id}:${s.recogidaLat},${s.recogidaLng}')
        .join('|');
    setState(() => _paradas = visibles);
    if (firma != _firmaParadas) {
      _firmaParadas = firma;
      _cargarRuta(); // La ruta se recalcula pasando por las paradas.
    }
  }

  Future<void> _cargarRuta() async {
    if (!_viaje.tieneCoordenadas) {
      setState(() => _cargandoRuta = false);
      return;
    }
    final RutaCalculada ruta = await UbicacionService.calcularRuta(
      LatLng(_viaje.origenLat, _viaje.origenLng),
      LatLng(_viaje.destinoLat, _viaje.destinoLng),
      paradas: _paradas
          .map((Solicitud s) => LatLng(s.recogidaLat!, s.recogidaLng!))
          .toList(),
    );
    if (!mounted) return;
    setState(() {
      _ruta = ruta;
      _cargandoRuta = false;
    });
    _encuadrar();
  }

  void _mensaje(String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  /// Envía la posición del conductor a Firestore mientras el viaje está en curso.
  Future<void> _empezarATransmitir() async {
    if (_subGps != null) return;
    try {
      final LatLng inicial = await UbicacionService.ubicacionActual();
      await _db.actualizarUbicacionConductor(
          _viaje.id!, inicial.latitude, inicial.longitude);
      if (!mounted) return;
      setState(() => _miUbicacion = true);
      _subGps = UbicacionService.seguirPosicion().listen((LatLng p) {
        _db.actualizarUbicacionConductor(_viaje.id!, p.latitude, p.longitude);
      }, onError: (Object _) {});
    } catch (e) {
      _mensaje(e is UbicacionException
          ? e.mensaje
          : 'No se pudo compartir tu ubicación');
    }
  }

  Future<void> _iniciarViaje() async {
    setState(() => _procesando = true);
    try {
      await _db.iniciarViaje(_viaje.id!);
      _mensaje('Viaje iniciado. Tus pasajeros ven tu ubicación en tiempo real');
    } catch (e) {
      _mensaje('No se pudo iniciar el viaje: $e');
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _finalizarViaje() async {
    setState(() => _procesando = true);
    try {
      _subGps?.cancel();
      _subGps = null;
      await _db.finalizarViaje(_viaje.id!);
      _mensaje('Viaje finalizado. Los pasajeros ya pueden calificarte');
    } catch (e) {
      _mensaje('No se pudo finalizar el viaje: $e');
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  void _encuadrar() {
    final GoogleMapController? c = _mapa;
    final List<LatLng> puntos = <LatLng>[
      ...?_ruta?.puntos,
      if (_viaje.conductorLat != null && _viaje.conductorLng != null)
        LatLng(_viaje.conductorLat!, _viaje.conductorLng!),
    ];
    if (c == null || puntos.length < 2) return;
    double minLat = puntos.first.latitude, maxLat = puntos.first.latitude;
    double minLng = puntos.first.longitude, maxLng = puntos.first.longitude;
    for (final LatLng p in puntos) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    if (minLat == maxLat) maxLat += 0.002;
    if (minLng == maxLng) maxLng += 0.002;
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      c
          .animateCamera(CameraUpdate.newLatLngBounds(
            LatLngBounds(
              southwest: LatLng(minLat, minLng),
              northeast: LatLng(maxLat, maxLng),
            ),
            60,
          ))
          .catchError((Object _) {});
    });
  }

  Set<Marker> _marcadores() {
    final Set<Marker> m = <Marker>{};
    if (_viaje.tieneCoordenadas) {
      m.add(Marker(
        markerId: const MarkerId('origen'),
        position: LatLng(_viaje.origenLat, _viaje.origenLng),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: InfoWindow(
            title: 'Origen: ${_viaje.origen}',
            snippet: 'Recogida: ${_viaje.puntoRecogida}'),
      ));
      m.add(Marker(
        markerId: const MarkerId('destino'),
        position: LatLng(_viaje.destinoLat, _viaje.destinoLng),
        infoWindow: InfoWindow(title: 'Destino: ${_viaje.destino}'),
      ));
    }
    for (int i = 0; i < _paradas.length; i++) {
      final Solicitud p = _paradas[i];
      m.add(Marker(
        markerId: MarkerId('parada_${p.id}'),
        position: LatLng(p.recogidaLat!, p.recogidaLng!),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        infoWindow: InfoWindow(
          title: _soyConductor
              ? 'Parada ${i + 1}: recoger a ${p.pasajeroNombre}'
              : 'Tu punto de recogida',
          snippet: '${p.recogidaNombre} · ${EstadoSolicitud.etiqueta(p.estado)}'
              '${_soyConductor && p.pasajeroTelefono.isNotEmpty ? ' · Cel ${p.pasajeroTelefono}' : ''}',
        ),
      ));
    }
    if (_viaje.estado == EstadoViaje.enCurso &&
        _viaje.conductorLat != null &&
        _viaje.conductorLng != null) {
      m.add(Marker(
        markerId: const MarkerId('conductor'),
        position: LatLng(_viaje.conductorLat!, _viaje.conductorLng!),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        infoWindow: InfoWindow(
            title: 'Conductor: ${_viaje.conductorNombre}',
            snippet: '${_viaje.vehiculo} · ${_viaje.placa}'),
      ));
    }
    return m;
  }

  String _textoActualizacion() {
    final DateTime? t = _viaje.ubicacionActualizada;
    if (t == null) return 'Esperando la ubicación del conductor…';
    final int s = DateTime.now().difference(t).inSeconds;
    if (s < 60) return 'Ubicación actualizada hace ${s < 0 ? 0 : s} s';
    return 'Ubicación actualizada hace ${s ~/ 60} min';
  }

  @override
  Widget build(BuildContext context) {
    final LatLng centro = _viaje.tieneCoordenadas
        ? LatLng(_viaje.origenLat, _viaje.origenLng)
        : UbicacionService.centroUts;

    return Scaffold(
      appBar: AppBar(
        title: Text(_viaje.estado == EstadoViaje.enCurso
            ? 'Viaje en curso'
            : 'Ruta del viaje'),
        backgroundColor: UniColors.azulOscuro,
        foregroundColor: UniColors.blanco,
        actions: [
          IconButton(
            tooltip: 'Ver toda la ruta',
            icon: const Icon(Icons.zoom_out_map_rounded),
            onPressed: () {
              setState(() => _seguirConductor = false);
              _encuadrar();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                GoogleMap(
                  initialCameraPosition:
                      CameraPosition(target: centro, zoom: 12.5),
                  onMapCreated: (GoogleMapController c) {
                    _mapa = c;
                    _encuadrar();
                  },
                  markers: _marcadores(),
                  polylines: _ruta == null
                      ? <Polyline>{}
                      : <Polyline>{
                          Polyline(
                            polylineId: const PolylineId('ruta'),
                            points: _ruta!.puntos,
                            color: UniColors.azul,
                            width: 6,
                          ),
                        },
                  myLocationEnabled: _miUbicacion,
                  myLocationButtonEnabled: _miUbicacion,
                  zoomControlsEnabled: false,
                ),
                if (_cargandoRuta)
                  const Positioned(
                    top: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Chip(label: Text('Calculando ruta…')),
                    ),
                  ),
                if (!_viaje.tieneCoordenadas)
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: UniColors.blanco,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Esta ruta se publicó sin ubicación en el mapa.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                if (!_soyConductor && _viaje.estado == EstadoViaje.enCurso)
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: FloatingActionButton.small(
                      heroTag: 'seguir',
                      tooltip: 'Seguir al conductor',
                      backgroundColor: UniColors.amarillo,
                      foregroundColor: UniColors.azulOscuro,
                      onPressed: () {
                        setState(() => _seguirConductor = true);
                        if (_viaje.conductorLat != null) {
                          _mapa?.animateCamera(CameraUpdate.newLatLngZoom(
                              LatLng(_viaje.conductorLat!, _viaje.conductorLng!),
                              15));
                        }
                      },
                      child: const Icon(Icons.directions_car_rounded),
                    ),
                  ),
              ],
            ),
          ),
          _panelInferior(),
        ],
      ),
    );
  }

  Widget _panelInferior() {
    final bool enCurso = _viaje.estado == EstadoViaje.enCurso;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      color: UniColors.blanco,
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_viaje.origen}  →  ${_viaje.destino}',
                    style: const TextStyle(
                      color: UniColors.texto,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: EstadoViaje.color(_viaje.estado)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    EstadoViaje.etiqueta(_viaje.estado),
                    style: TextStyle(
                      color: EstadoViaje.color(_viaje.estado),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (_ruta != null)
              Text(
                '${_ruta!.distanciaTexto} · ${_ruta!.duracionTexto} en carro'
                '${_ruta!.aproximada ? ' (aprox.)' : ''}',
                style: const TextStyle(color: UniColors.texto),
              ),
            if (_soyConductor && _paradas.isNotEmpty)
              Text(
                '${_paradas.length} ${_paradas.length == 1 ? 'pasajero por recoger' : 'pasajeros por recoger'} (marcadores naranja)',
                style: const TextStyle(
                    color: UniColors.azul,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700),
              ),
            Text(
              'Salida ${Fechas.hora(_viaje.horaInicio)} · ${Fechas.larga(_viaje.fecha)}',
              style: const TextStyle(color: UniColors.textoSuave, fontSize: 12.5),
            ),
            if (enCurso && !_soyConductor) ...[
              const SizedBox(height: 4),
              Text(
                _textoActualizacion(),
                style: const TextStyle(
                    color: UniColors.azul,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700),
              ),
            ],
            if (_soyConductor && _viaje.estado != EstadoViaje.finalizado) ...[
              const SizedBox(height: 12),
              if (enCurso)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Compartiendo tu ubicación en tiempo real. Mantén esta pantalla abierta.',
                    style: TextStyle(
                        color: UniColors.verde,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              BotonUniRide(
                texto: enCurso ? 'FINALIZAR VIAJE' : 'INICIAR VIAJE',
                icono: enCurso ? Icons.flag_rounded : Icons.play_arrow_rounded,
                fondo: enCurso ? UniColors.azulOscuro : UniColors.amarillo,
                colorTexto: enCurso ? UniColors.amarillo : UniColors.azulOscuro,
                cargando: _procesando,
                onPressed: enCurso ? _finalizarViaje : _iniciarViaje,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
