// Selector de ubicación con Google Maps: el usuario toca el mapa, elige un
// lugar frecuente o usa su ubicación actual (GPS). Devuelve un [Lugar].

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/models.dart';
import '../services/ubicacion_service.dart';
import '../theme/app_theme.dart';
import '../widgets/uniride_widgets.dart';

class SelectorUbicacionPage extends StatefulWidget {
  const SelectorUbicacionPage({
    super.key,
    required this.titulo,
    this.inicial,
  });

  final String titulo;
  final Lugar? inicial;

  @override
  State<SelectorUbicacionPage> createState() => _SelectorUbicacionPageState();
}

class _SelectorUbicacionPageState extends State<SelectorUbicacionPage> {
  GoogleMapController? _mapa;
  LatLng? _punto;
  final TextEditingController _nombreController = TextEditingController();
  bool _buscandoGps = false;
  bool _miUbicacionActiva = false;

  @override
  void initState() {
    super.initState();
    final Lugar? ini = widget.inicial;
    if (ini != null && !(ini.lat == 0 && ini.lng == 0)) {
      _punto = LatLng(ini.lat, ini.lng);
      _nombreController.text = ini.nombre;
    }
    UbicacionService.tienePermiso().then((bool ok) {
      if (mounted) setState(() => _miUbicacionActiva = ok);
    });
  }

  @override
  void dispose() {
    _nombreController.dispose();
    super.dispose();
  }

  void _mensaje(String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  void _marcar(LatLng p, {String? nombre}) {
    setState(() {
      _punto = p;
      _nombreController.text = nombre ?? UbicacionService.nombreSugerido(p);
    });
    _mapa?.animateCamera(CameraUpdate.newLatLngZoom(p, 15));
  }

  Future<void> _usarGps() async {
    setState(() => _buscandoGps = true);
    try {
      final LatLng p = await UbicacionService.ubicacionActual();
      if (!mounted) return;
      setState(() => _miUbicacionActiva = true);
      _marcar(p, nombre: 'Mi ubicación (${UbicacionService.nombreSugerido(p)})');
    } catch (e) {
      _mensaje(e is UbicacionException
          ? e.mensaje
          : 'No se pudo obtener tu ubicación');
    } finally {
      if (mounted) setState(() => _buscandoGps = false);
    }
  }

  void _confirmar() {
    final LatLng? p = _punto;
    if (p == null) {
      _mensaje('Toca el mapa para marcar el lugar');
      return;
    }
    final String nombre = _nombreController.text.trim().isEmpty
        ? UbicacionService.nombreSugerido(p)
        : _nombreController.text.trim();
    Navigator.of(context)
        .pop(Lugar(nombre: nombre, lat: p.latitude, lng: p.longitude));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UniColors.azul,
      appBar: AppBar(
        title: Text(widget.titulo),
        backgroundColor: UniColors.azulOscuro,
        foregroundColor: UniColors.blanco,
      ),
      body: Column(
        children: [
          // Lugares frecuentes.
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: Lugar.frecuentes
                  .map((Lugar l) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          label: Text(l.nombre),
                          avatar: const Icon(Icons.place_rounded,
                              size: 16, color: UniColors.azul),
                          onPressed: () =>
                              _marcar(LatLng(l.lat, l.lng), nombre: l.nombre),
                        ),
                      ))
                  .toList(),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _punto ?? UbicacionService.centroUts,
                    zoom: _punto == null ? 12.5 : 15,
                  ),
                  onMapCreated: (GoogleMapController c) => _mapa = c,
                  onTap: (LatLng p) => _marcar(p),
                  myLocationEnabled: _miUbicacionActiva,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  markers: _punto == null
                      ? <Marker>{}
                      : <Marker>{
                          Marker(
                            markerId: const MarkerId('seleccion'),
                            position: _punto!,
                            draggable: true,
                            onDragEnd: (LatLng p) => _marcar(p),
                          ),
                        },
                ),
                Positioned(
                  right: 14,
                  bottom: 14,
                  child: FloatingActionButton.extended(
                    heroTag: 'gps',
                    backgroundColor: UniColors.blanco,
                    foregroundColor: UniColors.azul,
                    onPressed: _buscandoGps ? null : _usarGps,
                    icon: _buscandoGps
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location_rounded),
                    label: const Text('Mi ubicación'),
                  ),
                ),
                if (_punto == null)
                  Positioned(
                    left: 14,
                    right: 14,
                    top: 14,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: UniColors.azulOscuro.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Toca el mapa, elige un lugar frecuente o usa tu ubicación actual',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: UniColors.blanco, fontSize: 13),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            color: UniColors.blanco,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  TextField(
                    controller: _nombreController,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del lugar',
                      prefixIcon: Icon(Icons.edit_location_alt_rounded,
                          color: UniColors.azul, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  BotonUniRide(
                    texto: 'CONFIRMAR UBICACIÓN',
                    icono: Icons.check_rounded,
                    onPressed: _confirmar,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
