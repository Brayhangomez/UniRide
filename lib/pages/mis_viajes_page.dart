// Pestaña "Mis viajes": para el pasajero muestra sus solicitudes de cupo
// (historial con estado, seguimiento y calificación) y para el conductor sus
// rutas publicadas y las solicitudes recibidas. Todo en TIEMPO REAL.

import 'dart:async';

import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/uniride_widgets.dart';
import 'ruta_mapa_page.dart';

class MisViajesPage extends StatefulWidget {
  const MisViajesPage({super.key, required this.usuario, this.activa = true});

  final Usuario usuario;

  /// true cuando la pestaña está a la vista (se recargan los datos al activarse).
  final bool activa;

  @override
  State<MisViajesPage> createState() => _MisViajesPageState();
}

class _MisViajesPageState extends State<MisViajesPage> {
  List<Solicitud> _solicitudes = <Solicitud>[];
  List<Viaje> _rutas = <Viaje>[];
  List<Solicitud> _recibidas = <Solicitud>[];
  bool _cargando = true;

  StreamSubscription<List<Solicitud>>? _subSolicitudes;
  StreamSubscription<List<Viaje>>? _subRutas;

  @override
  void initState() {
    super.initState();
    _escuchar();
  }

  @override
  void dispose() {
    _subSolicitudes?.cancel();
    _subRutas?.cancel();
    super.dispose();
  }

  /// Suscripciones en tiempo real: cuando el conductor confirma una solicitud
  /// el pasajero lo ve al instante, y viceversa.
  void _escuchar() {
    final DatabaseHelper db = DatabaseHelper.instancia;
    final String id = widget.usuario.id ?? '';

    if (_esConductor) {
      _subRutas = db.viajesStream(conductorId: id).listen((List<Viaje> rutas) {
        if (!mounted) return;
        setState(() {
          // Primero las activas / en curso, luego las finalizadas.
          _rutas = <Viaje>[
            ...rutas.where((Viaje v) => v.estado != EstadoViaje.finalizado),
            ...rutas.where((Viaje v) => v.estado == EstadoViaje.finalizado),
          ];
          _cargando = false;
        });
      }, onError: (Object _) {
        if (mounted) setState(() => _cargando = false);
      });
      _subSolicitudes =
          db.solicitudesDelConductor(id).listen((List<Solicitud> lista) {
        if (!mounted) return;
        setState(() {
          // Las pendientes arriba para que el conductor las responda.
          _recibidas = <Solicitud>[
            ...lista.where((Solicitud s) => s.estado == EstadoSolicitud.pendiente),
            ...lista.where((Solicitud s) => s.estado != EstadoSolicitud.pendiente),
          ];
        });
      });
      return;
    }

    _subSolicitudes =
        db.solicitudesDelPasajero(id).listen((List<Solicitud> lista) {
      if (!mounted) return;
      setState(() {
        _solicitudes = lista;
        _cargando = false;
      });
    }, onError: (Object _) {
      if (mounted) setState(() => _cargando = false);
    });
  }

  bool get _esConductor => widget.usuario.rol == Rol.conductor;

  void _mensaje(String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _cancelar(Solicitud solicitud) async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Cancelar solicitud'),
        content: const Text(
            '¿Seguro que quieres cancelar el cupo de este viaje?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('No, mantener'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: UniColors.azul),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;
    try {
      await DatabaseHelper.instancia.cancelarSolicitud(solicitud);
      _mensaje('Solicitud cancelada. El cupo quedó libre');
    } on ErrorUniRide catch (e) {
      _mensaje(e.mensaje);
    } catch (_) {
      _mensaje('No se pudo cancelar. Revisa tu conexión');
    }
  }

  /// El conductor confirma o rechaza una solicitud de cupo.
  Future<void> _responder(Solicitud solicitud, String estado) async {
    try {
      await DatabaseHelper.instancia.responderSolicitud(solicitud, estado);
      _mensaje(estado == EstadoSolicitud.confirmada
          ? 'Solicitud confirmada'
          : 'Solicitud rechazada. El cupo quedó libre');
    } catch (_) {
      _mensaje('No se pudo responder la solicitud. Revisa tu conexión');
    }
  }

  Future<void> _eliminarRuta(Viaje viaje) async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Eliminar ruta'),
        content: const Text(
            'Solo puedes eliminar rutas sin pasajeros. ¿Continuar?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: UniColors.azul),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;
    try {
      await DatabaseHelper.instancia.eliminarViaje(viaje.id!);
      _mensaje('Ruta eliminada');
    } on ErrorUniRide catch (e) {
      _mensaje(e.mensaje);
    } catch (_) {
      _mensaje('No se pudo eliminar la ruta. Revisa tu conexión');
    }
  }

  /// Abre el mapa del viaje (seguimiento en vivo o iniciar/finalizar).
  Future<void> _abrirMapa(String viajeId) async {
    final Viaje? viaje =
        await DatabaseHelper.instancia.viajeStream(viajeId).first;
    if (!mounted) return;
    if (viaje == null) {
      _mensaje('Este viaje ya no existe');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RutaMapaPage(viaje: viaje, usuario: widget.usuario),
      ),
    );
  }

  /// El pasajero califica al conductor de 1 a 5 estrellas.
  Future<void> _calificar(Solicitud solicitud) async {
    int estrellas = 5;
    final TextEditingController comentario = TextEditingController();
    final bool? enviar = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialog) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('Califica a ${solicitud.conductorNombre}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List<Widget>.generate(5, (int i) {
                  return IconButton(
                    onPressed: () => setDialog(() => estrellas = i + 1),
                    icon: Icon(
                      i < estrellas ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: UniColors.amarillo,
                      size: 34,
                    ),
                  );
                }),
              ),
              TextField(
                controller: comentario,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Comentario (opcional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Después'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: UniColors.azul),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Enviar'),
            ),
          ],
        ),
      ),
    );
    if (enviar != true) return;
    try {
      await DatabaseHelper.instancia
          .calificarConductor(solicitud, estrellas, comentario.text.trim());
      _mensaje('¡Gracias! Calificaste con $estrellas estrellas');
    } on ErrorUniRide catch (e) {
      _mensaje(e.mensaje);
    } catch (_) {
      _mensaje('No se pudo enviar la calificación');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UniColors.azul,
      body: Column(
        children: [
          EncabezadoNavy(
            titulo: 'Mis viajes',
            subtitulo: _esConductor
                ? 'Rutas que has publicado para los estudiantes'
                : 'Tus solicitudes de cupo e historial de viajes',
            icono: _esConductor
                ? Icons.route_rounded
                : Icons.confirmation_number_rounded,
          ),
          Expanded(
            child: _cargando
                ? const Center(
                    child: CircularProgressIndicator(color: UniColors.amarillo),
                  )
                : _esConductor
                    ? _listaRutas()
                    : _listaSolicitudes(),
          ),
        ],
      ),
    );
  }

  Widget _listaSolicitudes() {
    if (_solicitudes.isEmpty) {
      return const _Vacio(
        icono: Icons.confirmation_number_outlined,
        texto: 'Aún no has solicitado ningún viaje.\nBusca uno desde la pestaña Buscar.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
      children: _solicitudes
          .map((Solicitud s) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _TarjetaSolicitud(
                  solicitud: s,
                  onCancelar: () => _cancelar(s),
                  onSeguir: () => _abrirMapa(s.viajeId),
                  onCalificar: () => _calificar(s),
                ),
              ))
          .toList(),
    );
  }

  Widget _listaRutas() {
    if (_rutas.isEmpty && _recibidas.isEmpty) {
      return const _Vacio(
        icono: Icons.add_road_rounded,
        texto: 'Todavía no has publicado ninguna ruta.\nUsa "PUBLICAR RUTA" en Inicio.',
      );
    }
    final List<Solicitud> pendientes = _recibidas
        .where((Solicitud s) => s.estado == EstadoSolicitud.pendiente)
        .toList();
    final List<Solicitud> respondidas = _recibidas
        .where((Solicitud s) => s.estado != EstadoSolicitud.pendiente)
        .toList();

    Widget titulo(String texto) => Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 12),
          child: Text(
            texto,
            style: const TextStyle(
              color: UniColors.blanco,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        );

    Widget recibida(Solicitud s) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _TarjetaSolicitudRecibida(
            solicitud: s,
            onConfirmar: () => _responder(s, EstadoSolicitud.confirmada),
            onRechazar: () => _responder(s, EstadoSolicitud.rechazada),
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
      children: [
        // Primero lo que el conductor debe responder (llega en tiempo real).
        if (pendientes.isNotEmpty) ...[
          titulo('Solicitudes por responder (${pendientes.length})'),
          ...pendientes.map(recibida),
        ],
        titulo('Tus rutas'),
        ..._rutas.map((Viaje v) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _TarjetaRuta(
                viaje: v,
                onEliminar: () => _eliminarRuta(v),
                onMapa: () => _abrirMapa(v.id!),
              ),
            )),
        if (respondidas.isNotEmpty) ...[
          titulo('Pasajeros e historial'),
          ...respondidas.map(recibida),
        ],
      ],
    );
  }
}

/// Tarjeta de una solicitud que recibió el conductor (confirmar / rechazar).
class _TarjetaSolicitudRecibida extends StatelessWidget {
  const _TarjetaSolicitudRecibida({
    required this.solicitud,
    required this.onConfirmar,
    required this.onRechazar,
  });

  final Solicitud solicitud;
  final VoidCallback onConfirmar;
  final VoidCallback onRechazar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: UniColors.blanco,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  solicitud.pasajeroNombre.isEmpty
                      ? 'Pasajero'
                      : solicitud.pasajeroNombre,
                  style: const TextStyle(
                    color: UniColors.texto,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ChipEstado(estado: solicitud.estado),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${solicitud.origen} → ${solicitud.destino} · '
            '${Fechas.larga(solicitud.fecha)} · '
            '${Fechas.hora(solicitud.horaInicio)}',
            style: const TextStyle(
              color: UniColors.textoSuave,
              fontSize: 12.5,
            ),
          ),
          if (solicitud.recogidaNombre.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.place_rounded, size: 15, color: UniColors.azul),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Recoger en: ${solicitud.recogidaNombre}',
                    style: const TextStyle(
                      color: UniColors.azul,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (solicitud.pasajeroTelefono.isNotEmpty &&
              solicitud.estado == EstadoSolicitud.confirmada) ...[
            const SizedBox(height: 4),
            Text(
              'Celular: ${solicitud.pasajeroTelefono}',
              style: const TextStyle(
                color: UniColors.texto,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (solicitud.estado == EstadoSolicitud.pendiente) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: onRechazar,
                  icon: const Icon(Icons.close_rounded, size: 17),
                  label: const Text('Rechazar'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFE0524C),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton.icon(
                  onPressed: onConfirmar,
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: const Text('Confirmar'),
                  style: FilledButton.styleFrom(
                    backgroundColor: UniColors.verde,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Tarjeta de una solicitud de cupo del pasajero (historial).
class _TarjetaSolicitud extends StatelessWidget {
  const _TarjetaSolicitud({
    required this.solicitud,
    required this.onCancelar,
    required this.onSeguir,
    required this.onCalificar,
  });

  final Solicitud solicitud;
  final VoidCallback onCancelar;
  final VoidCallback onSeguir;
  final VoidCallback onCalificar;

  @override
  Widget build(BuildContext context) {
    final bool activa = EstadoSolicitud.ocupaCupo(solicitud.estado);
    final bool enCurso = solicitud.viajeEstado == EstadoViaje.enCurso;
    final bool finalizado = solicitud.viajeEstado == EstadoViaje.finalizado;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: UniColors.blanco,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${solicitud.origen} → ${solicitud.destino}',
                  style: const TextStyle(
                    color: UniColors.texto,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ChipEstado(estado: solicitud.estado),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Conductor: ${solicitud.conductorNombre}',
            style: const TextStyle(
              color: UniColors.textoSuave,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${Fechas.larga(solicitud.fecha)} · '
            '${Fechas.hora(solicitud.horaInicio)} · ${solicitud.precioTexto}',
            style: const TextStyle(
              color: UniColors.textoSuave,
              fontSize: 12.5,
            ),
          ),
          if (activa && (enCurso || finalizado)) ...[
            const SizedBox(height: 4),
            Text(
              'Viaje ${EstadoViaje.etiqueta(solicitud.viajeEstado).toLowerCase()}',
              style: TextStyle(
                color: EstadoViaje.color(solicitud.viajeEstado),
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          if (solicitud.calificada) ...[
            const SizedBox(height: 4),
            const Text(
              '★ Ya calificaste este viaje',
              style: TextStyle(
                color: UniColors.verde,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 4,
            children: [
              if (solicitud.estado == EstadoSolicitud.confirmada && !finalizado)
                TextButton.icon(
                  onPressed: onSeguir,
                  icon: Icon(
                      enCurso ? Icons.directions_car_rounded : Icons.map_outlined,
                      size: 17),
                  label: Text(enCurso ? 'Seguir en vivo' : 'Ver ruta'),
                  style: TextButton.styleFrom(foregroundColor: UniColors.verde),
                ),
              if (activa && solicitud.viajeEstado == EstadoViaje.activo)
                TextButton.icon(
                  onPressed: onCancelar,
                  icon: const Icon(Icons.close_rounded, size: 17),
                  label: const Text('Cancelar cupo'),
                  style: TextButton.styleFrom(foregroundColor: UniColors.azul),
                ),
              if (solicitud.puedeCalificar)
                FilledButton.icon(
                  onPressed: onCalificar,
                  icon: const Icon(Icons.star_rounded, size: 17),
                  label: const Text('Calificar conductor'),
                  style: FilledButton.styleFrom(
                    backgroundColor: UniColors.amarillo,
                    foregroundColor: UniColors.azulOscuro,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de una ruta publicada por el conductor.
class _TarjetaRuta extends StatelessWidget {
  const _TarjetaRuta({
    required this.viaje,
    required this.onEliminar,
    required this.onMapa,
  });

  final Viaje viaje;
  final VoidCallback onEliminar;
  final VoidCallback onMapa;

  @override
  Widget build(BuildContext context) {
    final int ocupados = viaje.cuposTotales - viaje.cuposDisponibles;
    final bool finalizado = viaje.estado == EstadoViaje.finalizado;
    final bool enCurso = viaje.estado == EstadoViaje.enCurso;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: finalizado
            ? UniColors.blanco.withValues(alpha: 0.85)
            : UniColors.blanco,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  viaje.ruta,
                  style: const TextStyle(
                    color: UniColors.texto,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: UniColors.verde.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '$ocupados/${viaje.cuposTotales} cupos',
                  style: const TextStyle(
                    color: UniColors.verde,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            EstadoViaje.etiqueta(viaje.estado),
            style: TextStyle(
              color: EstadoViaje.color(viaje.estado),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${Fechas.larga(viaje.fecha)} · '
            '${Fechas.rango(viaje.horaInicio, viaje.horaFin)} · ${viaje.precioTexto}',
            style: const TextStyle(color: UniColors.textoSuave, fontSize: 12.5),
          ),
          const SizedBox(height: 4),
          Text(
            '${viaje.vehiculo} — ${viaje.placa} · ${viaje.puntoRecogida}',
            style: const TextStyle(color: UniColors.textoSuave, fontSize: 12.5),
          ),
          if (!finalizado) ...[
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              children: [
                if (viaje.estado == EstadoViaje.activo)
                  TextButton.icon(
                    onPressed: onEliminar,
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: const Text('Eliminar'),
                    style: TextButton.styleFrom(
                        foregroundColor: UniColors.textoSuave),
                  ),
                FilledButton.icon(
                  onPressed: onMapa,
                  icon: Icon(
                      enCurso ? Icons.navigation_rounded : Icons.play_arrow_rounded,
                      size: 17),
                  label: Text(enCurso ? 'Viaje en curso' : 'Iniciar viaje'),
                  style: FilledButton.styleFrom(
                    backgroundColor: enCurso ? UniColors.azul : UniColors.verde,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Estado vacío reutilizable.
class _Vacio extends StatelessWidget {
  const _Vacio({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icono, color: UniColors.amarillo, size: 46),
            const SizedBox(height: 14),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: UniColors.blanco.withValues(alpha: 0.85),
                fontSize: 13.5,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
