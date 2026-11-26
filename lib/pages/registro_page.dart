// Paso 1: el usuario elige si se registra como PASAJERO o como CONDUCTOR.
// Paso 2: completa sus datos (nombre, correo institucional, contraseña y teléfono).

import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../pages/home_shell.dart';
import '../theme/app_theme.dart';
import '../widgets/uniride_widgets.dart';

class RegistroPage extends StatefulWidget {
  const RegistroPage({super.key});

  @override
  State<RegistroPage> createState() => _RegistroPageState();
}

class _RegistroPageState extends State<RegistroPage> {
  Rol? _rol;
  bool _pasoDatos = false;
  bool _cargando = false;
  bool _ocultarClave = true;

  final TextEditingController _nombreController = TextEditingController();
  final TextEditingController _correoController = TextEditingController();
  final TextEditingController _claveController = TextEditingController();
  final TextEditingController _telefonoController = TextEditingController();
  // Vehículo del conductor (objetivo: registro de estudiantes y vehículos).
  final TextEditingController _modeloController = TextEditingController();
  final TextEditingController _placaController = TextEditingController();
  final TextEditingController _colorController = TextEditingController();

  @override
  void dispose() {
    _modeloController.dispose();
    _placaController.dispose();
    _colorController.dispose();
    _nombreController.dispose();
    _correoController.dispose();
    _claveController.dispose();
    _telefonoController.dispose();
    super.dispose();
  }

  void _mensaje(String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  void _continuar() {
    if (_rol == null) {
      _mensaje('Selecciona tu rol para continuar');
      return;
    }
    setState(() => _pasoDatos = true);
  }

  Future<void> _registrar() async {
    final String nombre = _nombreController.text.trim();
    final String correo = _correoController.text.trim().toLowerCase();
    final String clave = _claveController.text;
    final String telefono = _telefonoController.text.trim();
    final bool esConductor = _rol == Rol.conductor;

    if (nombre.isEmpty || correo.isEmpty || clave.isEmpty) {
      _mensaje('Por favor, completa todos los campos');
      return;
    }
    // Solo estudiantes con correo institucional (RN-01).
    if (!esCorreoInstitucional(correo)) {
      _mensaje('Solo se permiten correos institucionales $kDominioInstitucional');
      return;
    }
    if (clave.length < 6) {
      _mensaje('La contraseña debe tener al menos 6 caracteres');
      return;
    }
    if (telefono.isNotEmpty && !RegExp(r'^3\d{9}$').hasMatch(telefono)) {
      _mensaje('Escribe un celular válido de 10 dígitos (ej. 3001234567)');
      return;
    }
    final Vehiculo vehiculo = Vehiculo(
      modelo: _modeloController.text.trim(),
      placa: _placaController.text.trim().toUpperCase(),
      color: _colorController.text.trim(),
    );
    if (esConductor) {
      if (!vehiculo.registrado) {
        _mensaje('Como conductor debes registrar tu vehículo y su placa');
        return;
      }
      if (!RegExp(r'^[A-Z]{3}-?\d{2}[A-Z0-9]$').hasMatch(vehiculo.placa)) {
        _mensaje('La placa debe tener el formato ABC-123 (o ABC-12D para moto)');
        return;
      }
    }

    setState(() => _cargando = true);
    try {
      final Usuario usuario = await DatabaseHelper.instancia.registrar(
        nombre: nombre,
        correo: correo,
        clave: clave,
        rol: _rol!,
        telefono: telefono,
        vehiculo: esConductor ? vehiculo : const Vehiculo(),
      );
      if (!mounted) return;
      setState(() => _cargando = false);
      _mensaje('¡Cuenta creada! Te enviamos un enlace a $correo para verificar tu correo');
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => HomeShell(usuario: usuario)),
        (Route<dynamic> _) => false,
      );
    } on ErrorUniRide catch (e) {
      if (!mounted) return;
      setState(() => _cargando = false);
      _mensaje(e.mensaje);
    } catch (_) {
      if (!mounted) return;
      setState(() => _cargando = false);
      _mensaje('No fue posible crear la cuenta. Revisa tu conexión');
    }
  }

  @override
  Widget build(BuildContext context) {
    // En el paso 2, "atrás" (flecha o botón del celular) vuelve a la
    // selección de rol en lugar de salir del registro.
    return PopScope(
      canPop: !_pasoDatos,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) setState(() => _pasoDatos = false);
      },
      child: Scaffold(
        backgroundColor: UniColors.azul,
        appBar: AppBar(
          backgroundColor: UniColors.azul,
          title: Text(
            _pasoDatos ? 'Paso 2 de 2 · Tus datos' : 'Paso 1 de 2 · Tu rol',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
            child: _pasoDatos ? _construirPasoDatos() : _construirPasoRol(),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // Paso 1: selección de rol
  // ------------------------------------------------------------------
  Widget _construirPasoRol() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          decoration: BoxDecoration(
            color: UniColors.azulOscuro,
            borderRadius: BorderRadius.circular(26),
          ),
          child: const Column(
            children: [
              Text(
                '¡Bienvenido a UniRide! 👋',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: UniColors.blanco,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              SizedBox(height: 8),
              Text(
                '¿Cómo deseas utilizar la aplicación?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: UniColors.amarillo,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        TarjetaRol(
          rol: Rol.pasajero,
          seleccionado: _rol == Rol.pasajero,
          onTap: () => setState(() => _rol = Rol.pasajero),
        ),
        TarjetaRol(
          rol: Rol.conductor,
          seleccionado: _rol == Rol.conductor,
          onTap: () => setState(() => _rol = Rol.conductor),
        ),
        const SizedBox(height: 6),
        BotonUniRide(
          texto: _rol == null
              ? 'Selecciona tu rol para continuar'
              : 'CONTINUAR COMO ${_rol!.etiqueta}',
          fondo: UniColors.amarillo,
          colorTexto: UniColors.azulOscuro,
          icono: Icons.arrow_forward_rounded,
          onPressed: _continuar,
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Paso 2: datos de la cuenta
  // ------------------------------------------------------------------
  Widget _construirPasoDatos() {
    final String rolTexto = _rol?.etiqueta ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: UniColors.azulOscuro,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              Icon(
                _rol == Rol.conductor
                    ? Icons.directions_car_filled_rounded
                    : Icons.person_rounded,
                color: UniColors.amarillo,
                size: 34,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tu rol en UniRide',
                      style: TextStyle(
                        color: UniColors.blanco.withValues(alpha: 0.7),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rolTexto,
                      style: const TextStyle(
                        color: UniColors.amarillo,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _pasoDatos = false),
                child: const Text(
                  'Cambiar',
                  style: TextStyle(
                    color: UniColors.blanco,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          decoration: BoxDecoration(
            color: UniColors.blanco,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            children: [
              TextField(
                controller: _nombreController,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(
                  color: UniColors.texto,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
                decoration: const InputDecoration(
                  labelText: 'Nombre completo',
                  prefixIcon: Icon(Icons.badge_outlined,
                      color: UniColors.azul, size: 20),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _correoController,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(
                  color: UniColors.texto,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
                decoration: const InputDecoration(
                  labelText: 'Correo institucional',
                  hintText: 'nombre.apellido@uts.edu.co',
                  helperText: 'Solo correos @uts.edu.co · te llegará un enlace de verificación',
                  helperMaxLines: 2,
                  prefixIcon:
                      Icon(Icons.mail_outline_rounded, color: UniColors.azul, size: 20),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _claveController,
                obscureText: _ocultarClave,
                style: const TextStyle(
                  color: UniColors.texto,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  helperText: 'Mínimo 6 caracteres',
                  prefixIcon:
                      Icon(Icons.lock_outline_rounded, color: UniColors.azul, size: 20),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _ocultarClave = !_ocultarClave),
                    icon: Icon(
                      _ocultarClave
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: UniColors.textoSuave,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _telefonoController,
                keyboardType: TextInputType.phone,
                style: const TextStyle(
                  color: UniColors.texto,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
                decoration: const InputDecoration(
                  labelText: 'Celular (opcional)',
                  hintText: '3001234567',
                  prefixIcon:
                      Icon(Icons.phone_outlined, color: UniColors.azul, size: 20),
                ),
              ),
              if (_rol == Rol.conductor) ...[
                const SizedBox(height: 20),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'TU VEHÍCULO',
                    style: TextStyle(
                      color: UniColors.textoSuave,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _modeloController,
                  textCapitalization: TextCapitalization.words,
                  style: const TextStyle(
                    color: UniColors.texto,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Marca y modelo',
                    hintText: 'Chevrolet Spark',
                    prefixIcon: Icon(Icons.directions_car_filled_rounded,
                        color: UniColors.azul, size: 20),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _placaController,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(
                    color: UniColors.texto,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Placa',
                    hintText: 'ABC-123',
                    prefixIcon:
                        Icon(Icons.pin_outlined, color: UniColors.azul, size: 20),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _colorController,
                  textCapitalization: TextCapitalization.words,
                  style: const TextStyle(
                    color: UniColors.texto,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Color (opcional)',
                    prefixIcon: Icon(Icons.palette_outlined,
                        color: UniColors.azul, size: 20),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        BotonUniRide(
          texto: 'CREAR CUENTA',
          icono: Icons.person_add_alt_1_rounded,
          cargando: _cargando,
          onPressed: _registrar,
        ),
      ],
    );
  }
}
