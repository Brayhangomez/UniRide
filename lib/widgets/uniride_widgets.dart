// Widgets reutilizables que replican los componentes del wireframe de UniRide.

import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Logotipo de UniRide: cuadro azul marino con el icono de carro.
class LogoUniRide extends StatelessWidget {
  const LogoUniRide({super.key, this.tamano = 104});

  final double tamano;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        color: UniColors.azulOscuro,
        borderRadius: BorderRadius.circular(tamano * 0.28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Icon(
        Icons.directions_car_filled_rounded,
        color: UniColors.amarillo,
        size: tamano * 0.46,
      ),
    );
  }
}

/// Título grande "UniRide" con el subtítulo de la marca.
class TituloMarca extends StatelessWidget {
  const TituloMarca({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          'UniRide',
          style: TextStyle(
            color: UniColors.blanco,
            fontSize: 46,
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Transporte compartido entre\nestudiantes',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: UniColors.blanco.withValues(alpha: 0.85),
            fontSize: 14,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

/// Botón en formato pastilla, el estilo de CTA del wireframe.
class BotonUniRide extends StatelessWidget {
  const BotonUniRide({
    super.key,
    required this.texto,
    required this.onPressed,
    this.fondo = UniColors.amarillo,
    this.colorTexto = UniColors.azulOscuro,
    this.icono,
    this.cargando = false,
    this.alto = 54,
  });

  final String texto;
  final VoidCallback? onPressed;
  final Color fondo;
  final Color colorTexto;
  final IconData? icono;
  final bool cargando;
  final double alto;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: alto,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: cargando ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: fondo,
          foregroundColor: colorTexto,
          disabledBackgroundColor: fondo.withValues(alpha: 0.6),
          elevation: 0,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
        child: cargando
            ? SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  valueColor: AlwaysStoppedAnimation<Color>(colorTexto),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icono != null) ...[
                    Icon(icono, size: 20, color: colorTexto),
                    const SizedBox(width: 8),
                  ],
                  // Si el texto no cabe completo, se reduce un poco.
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(texto, maxLines: 1),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Fila de formulario del wireframe: etiqueta arriba, valor en negrita abajo.
class CampoUniRide extends StatelessWidget {
  const CampoUniRide({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.icono,
    this.onTap,
    this.placeholder = 'Selecciona',
  });

  final String etiqueta;
  final String valor;
  final IconData icono;
  final VoidCallback? onTap;
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    final bool vacio = valor.isEmpty;
    return Material(
      color: UniColors.blanco,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: UniColors.blanco,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: UniColors.borde),
          ),
          child: Row(
            children: [
              Container(
                height: 40,
                width: 40,
                decoration: BoxDecoration(
                  color: UniColors.azul.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icono, color: UniColors.azul, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      etiqueta.toUpperCase(),
                      style: const TextStyle(
                        color: UniColors.textoSuave,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      vacio ? placeholder : valor,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: vacio ? UniColors.textoSuave : UniColors.texto,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: UniColors.textoSuave, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de selección de rol (PASAJERO / CONDUCTOR).
class TarjetaRol extends StatelessWidget {
  const TarjetaRol({
    super.key,
    required this.rol,
    required this.seleccionado,
    required this.onTap,
  });

  final Rol rol;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool esConductor = rol == Rol.conductor;
    final Color acento = esConductor ? UniColors.verde : UniColors.azul;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: UniColors.blanco,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: seleccionado ? acento : UniColors.borde,
          width: seleccionado ? 2.4 : 1,
        ),
        boxShadow: seleccionado
            ? [
                BoxShadow(
                  color: acento.withValues(alpha: 0.22),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  height: 58,
                  width: 58,
                  decoration: BoxDecoration(
                    color: acento.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    esConductor
                        ? Icons.directions_car_filled_rounded
                        : Icons.person_rounded,
                    color: acento,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rol.etiqueta,
                        style: const TextStyle(
                          color: UniColors.texto,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rol.descripcion,
                        style: const TextStyle(
                          color: UniColors.textoSuave,
                          fontSize: 12.5,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  seleccionado
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: seleccionado ? acento : UniColors.borde,
                  size: 26,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de un viaje disponible (wireframe "Viajes disponibles").
class TarjetaViaje extends StatelessWidget {
  const TarjetaViaje({
    super.key,
    required this.viaje,
    required this.onTap,
    this.extra,
  });

  final Viaje viaje;
  final VoidCallback onTap;

  /// Texto adicional (por ejemplo, la distancia al pasajero).
  final String? extra;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: UniColors.blanco,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: UniColors.blanco,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: UniColors.borde),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: UniColors.azulOscuro,
                    child: Text(
                      viaje.conductorNombre.isEmpty
                          ? '?'
                          : viaje.conductorNombre.substring(0, 1).toUpperCase(),
                      style: const TextStyle(
                        color: UniColors.amarillo,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      viaje.conductorNombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: UniColors.texto,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(Icons.star_rounded, color: UniColors.amarillo, size: 18),
                  const SizedBox(width: 2),
                  Text(
                    viaje.calificacion.toStringAsFixed(1),
                    style: const TextStyle(
                      color: UniColors.texto,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${viaje.ruta} · ${Fechas.hora(viaje.horaInicio)} · '
                '${viaje.cuposDisponibles} cupos · ${viaje.precioTexto}',
                style: const TextStyle(
                  color: UniColors.texto,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
              if (extra != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.near_me_rounded,
                        size: 14, color: UniColors.verde),
                    const SizedBox(width: 4),
                    Text(
                      extra!,
                      style: const TextStyle(
                        color: UniColors.verde,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.calendar_today_rounded,
                      size: 14, color: UniColors.textoSuave),
                  const SizedBox(width: 4),
                  Text(
                    Fechas.larga(viaje.fecha),
                    style: const TextStyle(
                      color: UniColors.textoSuave,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Ver detalle',
                    style: TextStyle(
                      color: UniColors.azul,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Icon(Icons.arrow_forward_rounded,
                      size: 16, color: UniColors.azul),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra de navegación inferior amarilla del wireframe.
class BarraNavegacion extends StatelessWidget {
  const BarraNavegacion({
    super.key,
    required this.indiceActual,
    required this.onCambio,
  });

  final int indiceActual;
  final ValueChanged<int> onCambio;

  static const List<List<dynamic>> _items = [
    [Icons.home_rounded, Icons.home_outlined, 'Inicio'],
    [Icons.search_rounded, Icons.search_rounded, 'Buscar'],
    [Icons.confirmation_number_rounded, Icons.confirmation_number_outlined, 'Mis viajes'],
    [Icons.person_rounded, Icons.person_outline_rounded, 'Perfil'],
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: UniColors.amarillo,
        boxShadow: [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 14,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: List.generate(_items.length, (int i) {
              final bool activo = i == indiceActual;
              final IconData icono = activo ? _items[i][0] as IconData : _items[i][1] as IconData;
              final String etiqueta = _items[i][2] as String;

              return Expanded(
                child: InkWell(
                  onTap: () => onCambio(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        height: 30,
                        width: 56,
                        decoration: BoxDecoration(
                          color: activo ? UniColors.azulOscuro : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          icono,
                          size: 19,
                          color: activo ? UniColors.amarillo : UniColors.azulOscuro,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        etiqueta,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: activo ? FontWeight.w800 : FontWeight.w600,
                          color: UniColors.azulOscuro,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Bloque azul marino con el título grande de las pantallas interiores.
class EncabezadoNavy extends StatelessWidget {
  const EncabezadoNavy({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.icono,
    this.onAtras,
  });

  final String titulo;
  final String? subtitulo;
  final IconData? icono;
  final VoidCallback? onAtras;

  @override
  Widget build(BuildContext context) {
    // Se suma el alto de la barra de estado para que la hora y la batería
    // del celular no queden encima del título.
    final double barraEstado = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, barraEstado + 14, 20, 22),
      decoration: const BoxDecoration(
        color: UniColors.azulOscuro,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onAtras != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkResponse(
                onTap: onAtras,
                radius: 24,
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.arrow_back_rounded,
                      color: UniColors.amarillo, size: 26),
                ),
              ),
            ),
          Row(
            children: [
              if (icono != null) ...[
                Icon(icono, color: UniColors.amarillo, size: 30),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  titulo,
                  style: const TextStyle(
                    color: UniColors.blanco,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
          if (subtitulo != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitulo!,
              style: TextStyle(
                color: UniColors.blanco.withValues(alpha: 0.75),
                fontSize: 13.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Etiqueta pequeña de estado (pendiente / confirmado / rechazado).
class ChipEstado extends StatelessWidget {
  const ChipEstado({super.key, required this.estado});

  final String estado;

  @override
  Widget build(BuildContext context) {
    final Color color = EstadoSolicitud.color(estado);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        EstadoSolicitud.etiqueta(estado),
        style: TextStyle(
          color: color == UniColors.amarillo ? UniColors.texto : color,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Avatares circulares con las iniciales del usuario.
class AvatarUsuario extends StatelessWidget {
  const AvatarUsuario({super.key, required this.iniciales, this.radio = 22});

  final String iniciales;
  final double radio;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radio,
      backgroundColor: UniColors.azulOscuro,
      child: Text(
        iniciales,
        style: TextStyle(
          color: UniColors.amarillo,
          fontWeight: FontWeight.w800,
          fontSize: radio * 0.8,
        ),
      ),
    );
  }
}


/// Opiniones de los pasajeros sobre un conductor, en tiempo real.
/// Se muestra en el detalle del viaje y en el perfil del conductor.
class ResenasConductor extends StatelessWidget {
  const ResenasConductor({
    super.key,
    required this.conductorId,
    this.titulo = 'Opiniones de pasajeros',
    this.maximo = 3,
  });

  final String conductorId;
  final String titulo;
  final int maximo;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Resena>>(
      stream: DatabaseHelper.instancia.resenasDelConductor(conductorId),
      builder: (BuildContext context, AsyncSnapshot<List<Resena>> snap) {
        final List<Resena> lista = snap.data ?? const <Resena>[];
        final List<Resena> visibles = lista.take(maximo).toList();
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: UniColors.blanco,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.reviews_rounded,
                      color: UniColors.azulOscuro, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      titulo,
                      style: const TextStyle(
                        color: UniColors.azulOscuro,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (lista.isNotEmpty)
                    Text(
                      '${lista.length} ${lista.length == 1 ? 'opinión' : 'opiniones'}',
                      style: const TextStyle(
                        color: UniColors.textoSuave,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (snap.connectionState == ConnectionState.waiting && lista.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: LinearProgressIndicator(minHeight: 2),
                )
              else if (lista.isEmpty)
                const Text(
                  'Aún no tiene opiniones. Las verás aquí cuando los pasajeros '
                  'califiquen sus viajes.',
                  style: TextStyle(
                      color: UniColors.textoSuave, fontSize: 12.5, height: 1.35),
                )
              else
                for (int i = 0; i < visibles.length; i++) ...[
                  if (i > 0) const Divider(height: 18, color: UniColors.borde),
                  _FilaResena(resena: visibles[i]),
                ],
            ],
          ),
        );
      },
    );
  }
}

class _FilaResena extends StatelessWidget {
  const _FilaResena({required this.resena});

  final Resena resena;

  @override
  Widget build(BuildContext context) {
    final DateTime? f = resena.fecha;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (int i = 1; i <= 5; i++)
              Icon(
                i <= resena.estrellas
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: UniColors.amarillo,
                size: 17,
              ),
            const Spacer(),
            if (f != null)
              Text(
                Fechas.larga(Fechas.corta(f)),
                style: const TextStyle(
                    color: UniColors.textoSuave, fontSize: 11.5),
              ),
          ],
        ),
        if (resena.comentario.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            '"${resena.comentario}"',
            style: const TextStyle(
              color: UniColors.texto,
              fontSize: 13,
              height: 1.35,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ],
    );
  }
}
