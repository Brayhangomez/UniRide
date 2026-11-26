// Pantalla de búsqueda de viajes del pasajero (wireframe "Encuentra tu viaje ideal"):
// campos de origen, destino, fecha y hora; listado de ofertas y botón BUSCAR VIAJES.
// Los resultados llegan en TIEMPO REAL desde Firestore y se pueden buscar
// según la ubicación actual del pasajero (GPS) y ver en Google Maps.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/uniride_widgets.dart';
import '../services/ubicacion_service.dart';
import 'detalle_viaje_page.dart';

class BuscarViajesPage extends StatefulWidget {
  const BuscarViajesPage({super.key, required this.usuario, this.activa = true});

  final Usuario usuario;

  /// true cuando la pestaña está a la vista (se recargan los datos al activarse).
  final bool activa;

  @override
  State<BuscarViajesPage> createState() => _BuscarViajesPageState();
}

class _BuscarViajesPageState extends State<BuscarViajesPage> {
  // Campos del formulario de búsqueda.
  String _origen = 'Girón';
  String _destino = 'UTS';
  DateTime _fecha = DateTime.now();
  // Rango amplio por defecto para no ocultar viajes; el pasajero lo ajusta.
  TimeOfDay _horaInicio = const TimeOfDay(hour: 5, minute: 0);
  TimeOfDay _horaFin = const TimeOfDay(hour: 23, minute: 0);

  List<Viaje> _viajes = <Viaje>[]; // Lo que se muestra (filtrado).
  bool _cargando = true;
  bool _filtrado = false; // true una vez que el usuario pulsó BUSCAR.
  StreamSubscription<List<Viaje>>? _sub;

  // Búsqueda por ubicación actual (pasajero).
  LatLng? _miUbicacion;
  bool _buscandoGps = false;
  static const double _radioKm = 5;

  /// Formatea una hora como HH:mm.
  String _hhmm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _escuchar();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  /// Se suscribe a los viajes en tiempo real. Sin filtros trae todos los
  /// vigentes; con BUSCAR trae los de la fecha elegida.
  void _escuchar() {
    _sub?.cancel();
    setState(() => _cargando = true);
    _sub = DatabaseHelper.instancia
        .viajesStream(fecha: _filtrado ? Fechas.corta(_fecha) : null)
        .listen((List<Viaje> lista) {
      if (!mounted) return;
      setState(() {
        _viajes = _aplicarFiltros(lista);
        _cargando = false;
      });
    }, onError: (Object _) {
      if (mounted) setState(() => _cargando = false);
    });
  }

  /// Quita tildes y mayúsculas para comparar "Girón" con "giron".
  static String _norm(String t) => t
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .trim();

  List<Viaje> _aplicarFiltros(List<Viaje> lista) {
    final String uid = widget.usuario.id ?? '';
    Iterable<Viaje> r = lista.where((Viaje v) =>
        v.vigente &&
        v.estado == EstadoViaje.activo &&
        v.tieneCupos &&
        v.conductorId != uid);

    if (_filtrado) {
      final int desde = _horaInicio.hour * 60 + _horaInicio.minute;
      final int hasta = _horaFin.hour * 60 + _horaFin.minute;
      final String destino = _norm(_destino);
      r = r.where((Viaje v) =>
          v.minutoInicio >= desde &&
          v.minutoInicio <= hasta &&
          (destino.isEmpty || _norm(v.destino).contains(destino)));

      if (_miUbicacion != null) {
        // Viajes que salen a menos de 5 km de donde está el pasajero.
        r = r.where((Viaje v) =>
            v.tieneCoordenadas && _distanciaA(v) <= _radioKm);
      } else {
        final String origen = _norm(_origen);
        r = r.where((Viaje v) =>
            origen.isEmpty || _norm(v.origen).contains(origen));
      }
    }

    final List<Viaje> resultado = r.toList();
    if (_miUbicacion != null) {
      resultado.sort((Viaje a, Viaje b) => _distanciaA(a).compareTo(_distanciaA(b)));
    }
    return resultado;
  }

  double _distanciaA(Viaje v) {
    final LatLng? p = _miUbicacion;
    if (p == null || !v.tieneCoordenadas) return double.infinity;
    return distanciaEntreKm(p.latitude, p.longitude, v.origenLat, v.origenLng);
  }


  Future<void> _buscar({bool avisar = true}) async {
    final int desde = _horaInicio.hour * 60 + _horaInicio.minute;
    final int hasta = _horaFin.hour * 60 + _horaFin.minute;
    if (hasta < desde) {
      _aviso('La hora final del rango debe ser posterior a la inicial');
      return;
    }
    _filtrado = true;
    _escuchar();
    // Espera el primer resultado para avisar si no hubo coincidencias.
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    if (avisar && _viajes.isEmpty) {
      _aviso('No hay viajes disponibles para esa búsqueda');
    }
  }

  void _limpiarFiltros() {
    setState(() {
      _filtrado = false;
      _miUbicacion = null;
    });
    _escuchar();
  }

  void _aviso(String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  /// Usa el GPS para buscar viajes que salgan cerca del pasajero.
  Future<void> _usarMiUbicacion() async {
    setState(() => _buscandoGps = true);
    try {
      final LatLng p = await UbicacionService.ubicacionActual();
      if (!mounted) return;
      setState(() {
        _miUbicacion = p;
        _origen = 'Mi ubicación (${UbicacionService.nombreSugerido(p)})';
      });
      await _buscar();
    } catch (e) {
      _aviso(e is UbicacionException ? e.mensaje : 'No se pudo obtener tu ubicación');
    } finally {
      if (mounted) setState(() => _buscandoGps = false);
    }
  }

  void _verEnMapa() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _MapaViajesPage(
          viajes: _viajes,
          miUbicacion: _miUbicacion,
          onAbrir: _abrirDetalle,
        ),
      ),
    );
  }

  Future<void> _elegirFecha() async {
    final DateTime? seleccionada = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (seleccionada != null) {
      setState(() => _fecha = seleccionada);
    }
  }

  Future<TimeOfDay?> _pedirHora(TimeOfDay inicial, String ayuda) {
    return showTimePicker(
      context: context,
      initialTime: inicial,
      helpText: ayuda,
      builder: (BuildContext context, Widget? child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
        child: child!,
      ),
    );
  }

  /// Pide la hora de inicio y luego la de fin (antes solo se podía cambiar
  /// la de inicio y la de fin quedaba fija en 7:00 AM).
  Future<void> _elegirRangoHora() async {
    final TimeOfDay? inicio = await _pedirHora(_horaInicio, 'HORA DE INICIO');
    if (inicio == null || !mounted) return;
    final TimeOfDay? fin = await _pedirHora(_horaFin, 'HORA DE FIN');
    if (fin == null || !mounted) return;
    setState(() {
      _horaInicio = inicio;
      _horaFin = fin;
    });
  }

  Future<void> _abrirDetalle(Viaje viaje) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => DetalleViajePage(viaje: viaje, usuario: widget.usuario),
      ),
    );
    // No hace falta recargar: la lista se actualiza sola en tiempo real.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UniColors.azul,
      body: Column(
        children: [
          // Barra superior amarilla con el título de la sección.
          Container(
            width: double.infinity,
            // Respeta la barra de estado del celular (hora, batería).
            padding: EdgeInsets.fromLTRB(
                20, MediaQuery.paddingOf(context).top + 14, 20, 14),
            color: UniColors.amarillo,
            child: Row(
              children: [
                const Icon(Icons.search_rounded,
                    color: UniColors.azulOscuro, size: 24),
                const SizedBox(width: 10),
                const Text(
                  'BUSCAR VIAJES',
                  style: TextStyle(
                    color: UniColors.azulOscuro,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),

          // Bloque azul marino con el título grande.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            decoration: const BoxDecoration(
              color: UniColors.azulOscuro,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            // Título en dos líneas para dejar más espacio a los resultados
            // en pantallas pequeñas (RNF-03).
            child: const Text(
              'Encuentra tu\nviaje ideal',
              style: TextStyle(
                color: UniColors.blanco,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
          ),

          Expanded(
            child: Container(
              width: double.infinity,
              color: UniColors.azul,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                children: [
                  CampoUniRide(
                    etiqueta: '¿Desde dónde?',
                    valor: _origen,
                    icono: Icons.trip_origin_rounded,
                    onTap: () => _elegirTexto(
                      titulo: 'Sitio de partida',
                      valor: _origen,
                      onOk: (String v) => setState(() {
                        _origen = v;
                        _miUbicacion = null;
                      }),
                    ),
                  ),
                  const SizedBox(height: 12),
                  CampoUniRide(
                    etiqueta: '¿A dónde?',
                    valor: _destino,
                    icono: Icons.flag_rounded,
                    onTap: () => _elegirTexto(
                      titulo: 'Sitio de destino',
                      valor: _destino,
                      onOk: (String v) => setState(() => _destino = v),
                    ),
                  ),
                  const SizedBox(height: 12),
                  CampoUniRide(
                    etiqueta: 'Fecha',
                    valor: Fechas.larga(Fechas.corta(_fecha)),
                    icono: Icons.calendar_today_rounded,
                    onTap: _elegirFecha,
                  ),
                  const SizedBox(height: 12),
                  CampoUniRide(
                    etiqueta: 'Hora',
                    valor: Fechas.rango(_hhmm(_horaInicio), _hhmm(_horaFin)),
                    icono: Icons.schedule_rounded,
                    onTap: _elegirRangoHora,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _buscandoGps ? null : _usarMiUbicacion,
                          icon: _buscandoGps
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: UniColors.blanco),
                                )
                              : const Icon(Icons.my_location_rounded, size: 18),
                          label: const Text('Cerca de mí'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: UniColors.blanco,
                            disabledForegroundColor:
                                UniColors.blanco.withValues(alpha: 0.7),
                            side: const BorderSide(color: UniColors.blanco),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _verEnMapa,
                          icon: const Icon(Icons.map_outlined, size: 18),
                          label: const Text('Ver en mapa'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: UniColors.blanco,
                            side: const BorderSide(color: UniColors.blanco),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_filtrado)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _limpiarFiltros,
                        child: const Text(
                          'Ver todos los viajes',
                          style: TextStyle(
                            color: UniColors.amarillo,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 18),

                  // Resultados.
                  Row(
                    children: [
                      const Text(
                        'Viajes disponibles: ',
                        style: TextStyle(
                          color: UniColors.blanco,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${_viajes.length}',
                        style: const TextStyle(
                          color: UniColors.amarillo,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_cargando)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: CircularProgressIndicator(color: UniColors.amarillo),
                      ),
                    )
                  else if (_viajes.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: UniColors.blanco.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: const [
                          Icon(Icons.no_transfer_rounded,
                              color: UniColors.amarillo, size: 34),
                          SizedBox(height: 10),
                          Text(
                            'No encontramos viajes con esos datos.\nPrueba con otra fecha o ruta.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: UniColors.blanco,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ..._viajes.map(
                      (Viaje v) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TarjetaViaje(
                          viaje: v,
                          extra: _miUbicacion != null && v.tieneCoordenadas
                              ? 'Sale a ${Formato.distancia(_distanciaA(v))} de ti'
                              : null,
                          onTap: () => _abrirDetalle(v),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Botón principal de búsqueda.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            color: UniColors.azul,
            child: BotonUniRide(
              texto: 'BUSCAR VIAJES',
              icono: Icons.travel_explore_rounded,
              cargando: _cargando,
              onPressed: _buscar,
            ),
          ),
        ],
      ),
    );
  }

  /// Diálogo simple para escribir el origen o el destino.
  Future<void> _elegirTexto({
    required String titulo,
    required String valor,
    required ValueChanged<String> onOk,
  }) async {
    final TextEditingController controller =
        TextEditingController(text: valor);
    final String? resultado = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(titulo),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Escribe aquí'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: UniColors.azul),
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
    // No se hace controller.dispose() aquí: el diálogo todavía se está
    // animando al cerrarse y usaría un controlador ya liberado (excepción).
    if (resultado != null && resultado.isNotEmpty) onOk(resultado);
  }
}


/// Mapa con los viajes disponibles: cada marcador es el punto de salida.
class _MapaViajesPage extends StatelessWidget {
  const _MapaViajesPage({
    required this.viajes,
    required this.miUbicacion,
    required this.onAbrir,
  });

  final List<Viaje> viajes;
  final LatLng? miUbicacion;
  final Future<void> Function(Viaje) onAbrir;

  @override
  Widget build(BuildContext context) {
    final List<Viaje> conMapa =
        viajes.where((Viaje v) => v.tieneCoordenadas).toList();
    final LatLng centro = miUbicacion ??
        (conMapa.isNotEmpty
            ? LatLng(conMapa.first.origenLat, conMapa.first.origenLng)
            : UbicacionService.centroUts);
    return Scaffold(
      appBar: AppBar(
        title: Text('Viajes en el mapa (${conMapa.length})'),
        backgroundColor: UniColors.azulOscuro,
        foregroundColor: UniColors.blanco,
      ),
      body: GoogleMap(
        initialCameraPosition: CameraPosition(target: centro, zoom: 12.5),
        myLocationEnabled: miUbicacion != null,
        myLocationButtonEnabled: miUbicacion != null,
        markers: conMapa
            .map((Viaje v) => Marker(
                  markerId: MarkerId(v.id ?? v.hashCode.toString()),
                  position: LatLng(v.origenLat, v.origenLng),
                  infoWindow: InfoWindow(
                    title: '${v.ruta} · ${Fechas.hora(v.horaInicio)}',
                    snippet:
                        '${v.conductorNombre} · ${v.cuposDisponibles} cupos · ${v.precioTexto} · Toca para ver',
                    onTap: () {
                      Navigator.of(context).pop();
                      onAbrir(v);
                    },
                  ),
                ))
            .toSet(),
      ),
    );
  }
}
