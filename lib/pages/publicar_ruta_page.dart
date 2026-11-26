// "Modo conductor": el conductor publica una ruta personalizada con origen,
// destino, fecha, horario, cupos, precio, vehículo y punto de recogida.
// La ruta queda visible para los pasajeros en la pantalla de búsqueda.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/uniride_widgets.dart';
import 'selector_ubicacion_page.dart';

class PublicarRutaPage extends StatefulWidget {
  const PublicarRutaPage({super.key, required this.usuario});

  final Usuario usuario;

  @override
  State<PublicarRutaPage> createState() => _PublicarRutaPageState();
}

class _PublicarRutaPageState extends State<PublicarRutaPage> {
  // Origen y destino con coordenadas, elegidos en Google Maps.
  Lugar _origen = Lugar.frecuentes[1]; // Girón
  Lugar _destino = Lugar.frecuentes[0]; // UTS
  final TextEditingController _cuposController = TextEditingController(text: '4');
  final TextEditingController _precioController = TextEditingController(text: '3000');
  final TextEditingController _vehiculoController = TextEditingController();
  final TextEditingController _placaController = TextEditingController();
  final TextEditingController _puntoController = TextEditingController();
  final TextEditingController _notasController = TextEditingController();

  DateTime _fecha = DateTime.now();
  TimeOfDay _horaInicio = const TimeOfDay(hour: 6, minute: 30);
  TimeOfDay _horaFin = const TimeOfDay(hour: 7, minute: 0);
  bool _cargando = false;

  @override
  void initState() {
    super.initState();
    // El vehículo registrado del conductor se carga automáticamente.
    _vehiculoController.text = widget.usuario.vehiculo.modelo;
    _placaController.text = widget.usuario.vehiculo.placa;
    _puntoController.text = 'Parque Principal de Girón';
    // Por defecto la próxima hora en punto.
    final DateTime proxima = DateTime.now().add(const Duration(hours: 1));
    _fecha = DateTime(proxima.year, proxima.month, proxima.day);
    _horaInicio = TimeOfDay(hour: proxima.hour, minute: 0);
    _horaFin = proxima.hour >= 23
        ? const TimeOfDay(hour: 23, minute: 59)
        : TimeOfDay(hour: proxima.hour + 1, minute: 0);
  }

  Future<void> _elegirLugar(bool esOrigen) async {
    final Lugar? lugar = await Navigator.of(context).push<Lugar>(
      MaterialPageRoute<Lugar>(
        builder: (_) => SelectorUbicacionPage(
          titulo: esOrigen ? 'Sitio de partida (A)' : 'Sitio de destino (B)',
          inicial: esOrigen ? _origen : _destino,
        ),
      ),
    );
    if (lugar == null || !mounted) return;
    setState(() {
      if (esOrigen) {
        _origen = lugar;
        _puntoController.text = lugar.nombre;
      } else {
        _destino = lugar;
      }
    });
  }

  @override
  void dispose() {
    _cuposController.dispose();
    _precioController.dispose();
    _vehiculoController.dispose();
    _placaController.dispose();
    _puntoController.dispose();
    _notasController.dispose();
    super.dispose();
  }

  void _mensaje(String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  String _hhmm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _elegirFecha() async {
    final DateTime? seleccionada = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(DateTime.now().year, DateTime.now().month,
          DateTime.now().day),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (seleccionada != null) setState(() => _fecha = seleccionada);
  }

  Future<void> _elegirHora(bool esInicio) async {
    final TimeOfDay? seleccionada = await showTimePicker(
      context: context,
      initialTime: esInicio ? _horaInicio : _horaFin,
      builder: (BuildContext context, Widget? child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
        child: child!,
      ),
    );
    if (seleccionada == null) return;
    setState(() {
      if (esInicio) {
        _horaInicio = seleccionada;
      } else {
        _horaFin = seleccionada;
      }
    });
  }

  int _minutos(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _publicar() async {
    final String origen = _origen.nombre.trim();
    final String destino = _destino.nombre.trim();
    final int cupos = int.tryParse(_cuposController.text.trim()) ?? 0;
    final int precio = int.tryParse(_precioController.text.trim()) ?? 0;

    if (kExigirCorreoVerificado && !widget.usuario.verificado) {
      _mensaje('Verifica tu correo institucional (Perfil) para publicar rutas');
      return;
    }
    if (origen.isEmpty || destino.isEmpty) {
      _mensaje('Completa el origen y el destino de la ruta');
      return;
    }
    if (_origen.distanciaKm(_destino.lat, _destino.lng) < 0.2) {
      _mensaje('El origen y el destino no pueden ser el mismo lugar');
      return;
    }
    if (cupos <= 0) {
      _mensaje('Indica al menos un cupo disponible');
      return;
    }
    if (cupos > 8) {
      _mensaje('Un viaje admite máximo 8 cupos');
      return;
    }
    if (_minutos(_horaFin) <= _minutos(_horaInicio)) {
      _mensaje('La hora de fin debe ser posterior a la hora de inicio');
      return;
    }
    final DateTime salida = DateTime(_fecha.year, _fecha.month, _fecha.day,
        _horaInicio.hour, _horaInicio.minute);
    if (salida.isBefore(DateTime.now())) {
      _mensaje('La hora de salida ya pasó. Elige una hora futura');
      return;
    }
    if (_vehiculoController.text.trim().isEmpty ||
        _placaController.text.trim().isEmpty) {
      _mensaje('Indica el vehículo y la placa');
      return;
    }

    setState(() => _cargando = true);

    final Viaje viaje = Viaje(
      conductorId: widget.usuario.id ?? '',
      conductorNombre: widget.usuario.nombre,
      calificacion: widget.usuario.calificacion,
      verificado: widget.usuario.verificado,
      origen: origen,
      destino: destino,
      origenLat: _origen.lat,
      origenLng: _origen.lng,
      destinoLat: _destino.lat,
      destinoLng: _destino.lng,
      fecha: Fechas.corta(_fecha),
      horaInicio: _hhmm(_horaInicio),
      horaFin: _hhmm(_horaFin),
      cuposTotales: cupos,
      cuposDisponibles: cupos,
      precio: precio,
      vehiculo: _vehiculoController.text.trim().isEmpty
          ? 'Vehículo por definir'
          : _vehiculoController.text.trim(),
      placa: _placaController.text.trim().isEmpty
          ? 'Sin placa'
          : _placaController.text.trim().toUpperCase(),
      puntoRecogida: _puntoController.text.trim().isEmpty
          ? 'Punto por definir'
          : _puntoController.text.trim(),
      notas: _notasController.text.trim(),
    );

    try {
      await DatabaseHelper.instancia.publicarViaje(viaje);
    } catch (_) {
      if (!mounted) return;
      setState(() => _cargando = false);
      _mensaje('No fue posible publicar la ruta. Inténtalo de nuevo');
      return;
    }

    if (!mounted) return;
    setState(() => _cargando = false);
    _mensaje('Ruta publicada. Los estudiantes ya pueden solicitarla');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UniColors.azul,
      body: Column(
        children: [
          EncabezadoNavy(
            titulo: 'Publicar ruta',
            subtitulo: 'Modo conductor · tus rutas son visibles para los pasajeros',
            icono: Icons.add_road_rounded,
            onAtras: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                  decoration: BoxDecoration(
                    color: UniColors.blanco,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Rotulo('Datos de la ruta'),
                      const SizedBox(height: 12),
                      CampoUniRide(
                        etiqueta: 'Sitio de partida (A) · mapa',
                        valor: _origen.nombre,
                        icono: Icons.trip_origin_rounded,
                        onTap: () => _elegirLugar(true),
                      ),
                      const SizedBox(height: 12),
                      CampoUniRide(
                        etiqueta: 'Sitio de destino (B) · mapa',
                        valor: _destino.nombre,
                        icono: Icons.flag_rounded,
                        onTap: () => _elegirLugar(false),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Distancia aproximada: '
                        '${Formato.distancia(_origen.distanciaKm(_destino.lat, _destino.lng))}',
                        style: const TextStyle(
                          color: UniColors.textoSuave,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      CampoUniRide(
                        etiqueta: 'Fecha del viaje',
                        valor: Fechas.larga(Fechas.corta(_fecha)),
                        icono: Icons.calendar_today_rounded,
                        onTap: _elegirFecha,
                      ),
                      const SizedBox(height: 12),
                      CampoUniRide(
                        etiqueta: 'Hora de inicio',
                        valor: Fechas.hora(_hhmm(_horaInicio)),
                        icono: Icons.schedule_rounded,
                        onTap: () => _elegirHora(true),
                      ),
                      const SizedBox(height: 12),
                      CampoUniRide(
                        etiqueta: 'Hora de fin',
                        valor: Fechas.hora(_hhmm(_horaFin)),
                        icono: Icons.schedule_rounded,
                        onTap: () => _elegirHora(false),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                  decoration: BoxDecoration(
                    color: UniColors.blanco,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Rotulo('Cupos y tarifa'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _campo(
                              _cuposController,
                              'Cupos',
                              Icons.airline_seat_recline_normal_rounded,
                              soloNumeros: true,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _campo(
                              _precioController,
                              'Precio (\$)',
                              Icons.payments_outlined,
                              soloNumeros: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const _Rotulo('Vehículo y punto de recogida'),
                      const SizedBox(height: 12),
                      _campo(_vehiculoController, 'Vehículo',
                          Icons.directions_car_filled_rounded),
                      const SizedBox(height: 12),
                      _campo(_placaController, 'Placa', Icons.pin_outlined),
                      const SizedBox(height: 12),
                      _campo(_puntoController, 'Punto de recogida',
                          Icons.place_outlined),
                      const SizedBox(height: 12),
                      _campo(_notasController, 'Notas (opcional)',
                          Icons.notes_rounded),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                BotonUniRide(
                  texto: 'PUBLICAR RUTA',
                  icono: Icons.publish_rounded,
                  cargando: _cargando,
                  onPressed: _publicar,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _campo(
    TextEditingController controller,
    String etiqueta,
    IconData icono, {
    bool soloNumeros = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType:
          soloNumeros ? TextInputType.number : TextInputType.text,
      // Solo dígitos: evita comas, puntos o signos en cupos y precio.
      inputFormatters: soloNumeros
          ? <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly]
          : null,
      style: const TextStyle(
        color: UniColors.texto,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: etiqueta,
        prefixIcon: Icon(icono, color: UniColors.azul, size: 20),
      ),
    );
  }
}

/// Subtítulo de un bloque del formulario.
class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Text(
      texto.toUpperCase(),
      style: const TextStyle(
        color: UniColors.textoSuave,
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.7,
      ),
    );
  }
}
