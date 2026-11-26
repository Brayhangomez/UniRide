// Pantalla de inicio. Cambia según el rol: el pasajero ve accesos rápidos a
// la búsqueda de viajes y el conductor ve el acceso al modo conductor.

import 'dart:async';

import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/uniride_widgets.dart';
import 'detalle_viaje_page.dart';
import 'publicar_ruta_page.dart';

class InicioPage extends StatefulWidget {
  const InicioPage({
    super.key,
    required this.usuario,
    required this.alCambiarPestana,
    this.activa = true,
  });

  final Usuario usuario;
  final ValueChanged<int> alCambiarPestana;

  /// true cuando la pestaña está a la vista (se recargan los datos al activarse).
  final bool activa;

  @override
  State<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends State<InicioPage> {
  List<Viaje> _viajes = <Viaje>[];
  int _viajesPublicados = 0;
  int _cuposSolicitados = 0;
  bool _cargando = true;

  StreamSubscription<List<Viaje>>? _subViajes;
  StreamSubscription<List<Solicitud>>? _subSolicitudes;

  @override
  void initState() {
    super.initState();
    _escuchar();
  }

  @override
  void dispose() {
    _subViajes?.cancel();
    _subSolicitudes?.cancel();
    super.dispose();
  }

  /// Escucha los datos en TIEMPO REAL: cuando un conductor publica una ruta
  /// o un pasajero toma un cupo, la pantalla se actualiza sola.
  void _escuchar() {
    final DatabaseHelper db = DatabaseHelper.instancia;
    final String uid = widget.usuario.id ?? '';
    _subViajes?.cancel();
    _subSolicitudes?.cancel();

    // El conductor solo ve SUS rutas; el pasajero ve las vigentes con cupo.
    _subViajes = db
        .viajesStream(conductorId: _esConductor ? uid : null)
        .listen((List<Viaje> viajes) {
      if (!mounted) return;
      setState(() {
        _viajes = _esConductor
            ? viajes.where((Viaje v) => v.estado != EstadoViaje.finalizado).toList()
            : viajes
                .where((Viaje v) =>
                    v.vigente &&
                    v.tieneCupos &&
                    v.estado == EstadoViaje.activo &&
                    v.conductorId != uid)
                .toList();
        _viajesPublicados = viajes.length;
        _cargando = false;
      });
    }, onError: (Object _) {
      if (mounted) setState(() => _cargando = false);
    });

    if (_esConductor) {
      _subSolicitudes =
          db.solicitudesDelConductor(uid).listen((List<Solicitud> lista) {
        if (!mounted) return;
        setState(() {
          _cuposSolicitados = lista
              .where((Solicitud s) => EstadoSolicitud.ocupaCupo(s.estado))
              .length;
        });
      });
    }
  }

  Future<void> _cargar() async {
    _escuchar();
  }

  void _abrirDetalle(Viaje v) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetalleViajePage(viaje: v, usuario: widget.usuario),
      ),
    );
  }

  bool get _esConductor => widget.usuario.rol == Rol.conductor;

  void _irAPublicarRuta() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PublicarRutaPage(usuario: widget.usuario),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UniColors.azul,
      body: RefreshIndicator(
        color: UniColors.azul,
        onRefresh: _cargar,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 26),
          children: [
            // Cabecera azul con saludo y avatar.
            Container(
              width: double.infinity,
              // Respeta la barra de estado del celular (hora, batería).
              padding: EdgeInsets.fromLTRB(
                  20, MediaQuery.paddingOf(context).top + 16, 20, 26),
              decoration: const BoxDecoration(
                color: UniColors.azul,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AvatarUsuario(iniciales: widget.usuario.iniciales, radio: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hola, ${widget.usuario.nombre.split(' ').first}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: UniColors.blanco,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              _esConductor ? 'Modo conductor' : 'Modo pasajero',
                              style: TextStyle(
                                color: UniColors.amarillo,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: UniColors.blanco.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'UniRide',
                          style: TextStyle(
                            color: UniColors.blanco,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: UniColors.azulOscuro,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _esConductor
                              ? 'Ofrece un viaje y lleva pasajeros.'
                              : 'Encuentra tu viaje ideal',
                          style: const TextStyle(
                            color: UniColors.blanco,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _esConductor
                              ? 'Publica tus rutas y los estudiantes te encuentran.'
                              : 'Busca viajes disponibles y elige el que prefieras.',
                          style: TextStyle(
                            color: UniColors.blanco.withValues(alpha: 0.75),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 16),
                        BotonUniRide(
                          texto: _esConductor ? 'PUBLICAR RUTA' : 'BUSCAR VIAJES',
                          icono: _esConductor
                              ? Icons.add_road_rounded
                              : Icons.travel_explore_rounded,
                          onPressed: _esConductor
                              ? _irAPublicarRuta
                              : () => widget.alCambiarPestana(1),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Indicadores.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Row(
                children: [
                  _TarjetaIndicador(
                    titulo: _esConductor ? 'Rutas' : 'Viajes',
                    valor: '${_esConductor ? _viajesPublicados : _viajes.length}',
                    icono: Icons.route_rounded,
                  ),
                  const SizedBox(width: 12),
                  _TarjetaIndicador(
                    titulo: _esConductor ? 'Cupos tomados' : 'Cupos libres',
                    valor: '${_esConductor ? _cuposSolicitados : _viajes.fold<int>(0, (int s, Viaje v) => s + v.cuposDisponibles)}',
                    icono: Icons.airline_seat_recline_normal_rounded,
                  ),
                ],
              ),
            ),

            // Listado de viajes recientes.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
              child: Row(
                children: [
                  Text(
                    _esConductor ? 'Tus rutas publicadas' : 'Viajes disponibles',
                    style: const TextStyle(
                      color: UniColors.blanco,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => widget.alCambiarPestana(_esConductor ? 2 : 1),
                    child: const Text(
                      'Ver todo',
                      style: TextStyle(
                        color: UniColors.amarillo,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: UniColors.blanco.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _esConductor
                        ? 'Todavía no tienes rutas activas. Toca PUBLICAR RUTA.'
                        : 'No hay viajes disponibles por ahora. Te avisamos aquí apenas un conductor publique uno.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: UniColors.blanco, fontSize: 13),
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: _viajes
                      .take(3)
                      .map(
                        (Viaje v) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TarjetaViaje(
                            viaje: v,
                            onTap: () => _abrirDetalle(v),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta con un indicador numérico.
class _TarjetaIndicador extends StatelessWidget {
  const _TarjetaIndicador({
    required this.titulo,
    required this.valor,
    required this.icono,
  });

  final String titulo;
  final String valor;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: UniColors.blanco,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              height: 42,
              width: 42,
              decoration: BoxDecoration(
                color: UniColors.amarillo.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icono, color: UniColors.azulOscuro, size: 21),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    valor,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: UniColors.texto,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    titulo,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: UniColors.textoSuave,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
