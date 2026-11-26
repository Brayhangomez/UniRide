// Pestaña "Perfil": datos de la cuenta, rol, estadísticas y cierre de sesión.

import 'dart:async';

import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/uniride_widgets.dart';
import 'login_page.dart';

class PerfilPage extends StatefulWidget {
  const PerfilPage({super.key, required this.usuario, this.activa = true});

  final Usuario usuario;

  /// true cuando la pestaña está a la vista (se recargan los datos al activarse).
  final bool activa;

  @override
  State<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends State<PerfilPage> {
  int _solicitudes = 0;
  int _rutas = 0;
  // Viajes ya finalizados con cupo confirmado y su valor total.
  int _realizados = 0;
  int _dinero = 0;
  late Usuario _usuario;
  bool _revisando = false;
  StreamSubscription<Usuario?>? _subUsuario;
  StreamSubscription<List<Viaje>>? _subRutas;
  StreamSubscription<List<Solicitud>>? _subSolicitudes;
  StreamSubscription<List<Solicitud>>? _subRecibidas;

  /// Cuenta los viajes terminados con cupo confirmado y suma su precio.
  void _resumir(List<Solicitud> lista) {
    final List<Solicitud> hechas = lista
        .where((Solicitud s) =>
            s.estado == EstadoSolicitud.confirmada &&
            s.viajeEstado == EstadoViaje.finalizado)
        .toList();
    if (!mounted) return;
    setState(() {
      _realizados = hechas.length;
      _dinero = hechas.fold<int>(0, (int t, Solicitud s) => t + s.precio);
    });
  }

  @override
  void initState() {
    super.initState();
    _usuario = widget.usuario;
    final DatabaseHelper db = DatabaseHelper.instancia;
    final String id = widget.usuario.id ?? '';
    // Perfil y estadísticas en tiempo real (la calificación cambia sola).
    _subUsuario = db.usuarioStream(id).listen((Usuario? u) {
      if (u != null && mounted) setState(() => _usuario = u);
    });
    if (widget.usuario.rol == Rol.conductor) {
      _subRutas = db.viajesStream(conductorId: id).listen((List<Viaje> l) {
        if (mounted) setState(() => _rutas = l.length);
      });
      _subRecibidas = db.solicitudesDelConductor(id).listen(_resumir);
    } else {
      _subSolicitudes = db.solicitudesDelPasajero(id).listen((List<Solicitud> l) {
        if (mounted) setState(() => _solicitudes = l.length);
        _resumir(l);
      });
    }
  }

  @override
  void dispose() {
    _subUsuario?.cancel();
    _subRutas?.cancel();
    _subSolicitudes?.cancel();
    _subRecibidas?.cancel();
    super.dispose();
  }

  void _mensaje(String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _reenviarVerificacion() async {
    try {
      await DatabaseHelper.instancia.reenviarVerificacion();
      _mensaje('Enlace enviado a ${_usuario.correo}. Revisa también el correo no deseado');
    } on ErrorUniRide catch (e) {
      _mensaje(e.mensaje);
    } catch (_) {
      _mensaje('No se pudo enviar el correo');
    }
  }

  Future<void> _yaVerifique() async {
    setState(() => _revisando = true);
    final bool ok = await DatabaseHelper.instancia.comprobarVerificacion();
    if (!mounted) return;
    setState(() => _revisando = false);
    _mensaje(ok
        ? '¡Correo verificado! Ya tienes la insignia de usuario verificado'
        : 'Aún no has abierto el enlace que llegó a tu correo');
  }

  Future<void> _cerrarSesion() async {
    final bool? salir = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Cerrar sesión'),
        content: const Text('¿Quieres salir de tu cuenta de UniRide?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: UniColors.azul),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );

    if (salir != true || !mounted) return;
    await DatabaseHelper.instancia.cerrarSesion();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      (Route<dynamic> _) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool esConductor = _usuario.rol == Rol.conductor;

    return Scaffold(
      backgroundColor: UniColors.azul,
      body: Column(
        children: [
          EncabezadoNavy(
            titulo: 'Perfil',
            subtitulo: 'Tus datos dentro de UniRide',
            icono: Icons.person_rounded,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
              children: [
                // Tarjeta de usuario.
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: UniColors.blanco,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      AvatarUsuario(iniciales: _usuario.iniciales, radio: 30),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _usuario.nombre,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: UniColors.texto,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: (esConductor ? UniColors.verde : UniColors.azul)
                                    .withValues(alpha: 0.13),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                esConductor ? 'CONDUCTOR' : 'PASAJERO',
                                style: TextStyle(
                                  color: esConductor ? UniColors.verde : UniColors.azul,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Datos de contacto.
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: UniColors.blanco,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    children: [
                      _FilaDato(
                        icono: Icons.mail_outline_rounded,
                        etiqueta: 'Correo institucional',
                        valor: _usuario.correo,
                      ),
                      const Divider(height: 24, color: UniColors.borde),
                      _FilaDato(
                        icono: Icons.phone_outlined,
                        etiqueta: 'Teléfono',
                        valor: _usuario.telefono.isEmpty
                            ? 'No registrado'
                            : _usuario.telefono,
                      ),
                      // La calificación y el vehículo solo aplican al conductor.
                      if (esConductor) ...[
                        const Divider(height: 24, color: UniColors.borde),
                        _FilaDato(
                          icono: Icons.star_rounded,
                          etiqueta: 'Calificación',
                          valor: _usuario.numCalificaciones == 0
                              ? 'Sin calificaciones aún'
                              : '${_usuario.calificacion.toStringAsFixed(1)} / 5.0 '
                                  '(${_usuario.numCalificaciones} ${_usuario.numCalificaciones == 1 ? 'viaje' : 'viajes'})',
                        ),
                        const Divider(height: 24, color: UniColors.borde),
                        _FilaDato(
                          icono: Icons.directions_car_filled_rounded,
                          etiqueta: 'Vehículo registrado',
                          valor: _usuario.vehiculo.toString(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Verificación del correo institucional.
                if (!_usuario.verificado)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: UniColors.amarillo,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Verifica tu correo institucional',
                          style: TextStyle(
                            color: UniColors.azulOscuro,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Te enviamos un enlace a ${_usuario.correo}. Ábrelo para obtener la insignia de usuario verificado.',
                          style: const TextStyle(
                              color: UniColors.azulOscuro, fontSize: 12.5),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: _reenviarVerificacion,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: UniColors.azulOscuro,
                                side: const BorderSide(color: UniColors.azulOscuro),
                              ),
                              child: const Text('Reenviar enlace'),
                            ),
                            FilledButton(
                              onPressed: _revisando ? null : _yaVerifique,
                              style: FilledButton.styleFrom(
                                backgroundColor: UniColors.azulOscuro,
                              ),
                              child: Text(_revisando ? 'Revisando…' : 'Ya lo verifiqué'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                // Estadísticas.
                Row(
                  children: [
                    Expanded(
                      child: _TarjetaDato(
                        titulo: esConductor ? 'Rutas publicadas' : 'Cupos solicitados',
                        valor: '${esConductor ? _rutas : _solicitudes}',
                        icono: Icons.insights_rounded,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _TarjetaDato(
                        titulo: 'Verificación',
                        valor: _usuario.verificado ? 'Sí' : 'Pendiente',
                        icono: Icons.verified_user_rounded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _TarjetaDato(
                        titulo: esConductor ? 'Pasajeros llevados' : 'Viajes realizados',
                        valor: '$_realizados',
                        icono: esConductor
                            ? Icons.groups_rounded
                            : Icons.check_circle_rounded,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _TarjetaDato(
                        titulo: esConductor ? 'Ganado en viajes' : 'Pagado en viajes',
                        valor: Formato.pesos(_dinero),
                        icono: Icons.payments_rounded,
                      ),
                    ),
                  ],
                ),
                if (esConductor) ...[
                  const SizedBox(height: 16),
                  ResenasConductor(
                    conductorId: _usuario.id ?? '',
                    titulo: 'Lo que dicen tus pasajeros',
                  ),
                ],
                const SizedBox(height: 20),

                // Cierre de sesión.
                BotonUniRide(
                  texto: 'CERRAR SESIÓN',
                  fondo: UniColors.blanco,
                  colorTexto: UniColors.azulOscuro,
                  icono: Icons.logout_rounded,
                  onPressed: _cerrarSesion,
                ),
                const SizedBox(height: 14),
                const Text(
                  'UniRide · Transporte compartido entre estudiantes',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: UniColors.blanco,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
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

/// Fila etiqueta / valor dentro de la tarjeta de datos.
class _FilaDato extends StatelessWidget {
  const _FilaDato({
    required this.icono,
    required this.etiqueta,
    required this.valor,
  });

  final IconData icono;
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icono, color: UniColors.azul, size: 19),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                etiqueta,
                style: const TextStyle(
                  color: UniColors.textoSuave,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                valor,
                style: const TextStyle(
                  color: UniColors.texto,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tarjeta con un dato destacado.
class _TarjetaDato extends StatelessWidget {
  const _TarjetaDato({
    required this.titulo,
    required this.valor,
    required this.icono,
  });

  final String titulo;
  final String valor;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: UniColors.blanco,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: UniColors.azul, size: 22),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              valor,
              style: const TextStyle(
                color: UniColors.texto,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            titulo,
            style: const TextStyle(
              color: UniColors.textoSuave,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
