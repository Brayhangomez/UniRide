// Pantalla de inicio de sesión de UniRide.
// Fondo azul con el bloque de marca, tarjeta blanca con las credenciales
// y panel inferior amarillo con el enlace de registro.

import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/models.dart';
import '../pages/home_shell.dart';
import '../pages/registro_page.dart';
import '../theme/app_theme.dart';
import '../widgets/uniride_widgets.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _correoController = TextEditingController();
  final TextEditingController _claveController = TextEditingController();
  bool _ocultarClave = true;
  bool _cargando = false;

  @override
  void dispose() {
    _correoController.dispose();
    _claveController.dispose();
    super.dispose();
  }

  void _mensaje(String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _ingresar() async {
    final String correo = _correoController.text.trim().toLowerCase();
    final String clave = _claveController.text;

    if (correo.isEmpty || clave.isEmpty) {
      _mensaje('Por favor, completa todos los campos');
      return;
    }
    if (!esCorreoInstitucional(correo)) {
      _mensaje('Usa tu correo institucional $kDominioInstitucional');
      return;
    }

    setState(() => _cargando = true);
    try {
      final Usuario usuario =
          await DatabaseHelper.instancia.iniciarSesion(correo, clave);
      if (!mounted) return;
      setState(() => _cargando = false);
      _abrirApp(usuario);
    } on ErrorUniRide catch (e) {
      if (!mounted) return;
      setState(() => _cargando = false);
      _mensaje(e.mensaje);
    } catch (_) {
      if (!mounted) return;
      setState(() => _cargando = false);
      _mensaje('No fue posible iniciar sesión. Revisa tu conexión');
    }
  }

  /// Envía el correo para restablecer la contraseña.
  Future<void> _olvideClave() async {
    final String correo = _correoController.text.trim().toLowerCase();
    if (!esCorreoInstitucional(correo)) {
      _mensaje('Escribe arriba tu correo institucional y vuelve a tocar aquí');
      return;
    }
    try {
      await DatabaseHelper.instancia.recuperarClave(correo);
      _mensaje('Te enviamos un enlace a $correo para cambiar tu contraseña');
    } on ErrorUniRide catch (e) {
      _mensaje(e.mensaje);
    } catch (_) {
      _mensaje('No se pudo enviar el correo. Revisa tu conexión');
    }
  }

  void _abrirApp(Usuario usuario) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => HomeShell(usuario: usuario)),
    );
  }

  void _irARegistro() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RegistroPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UniColors.azul,
      // bottom: false para que el panel amarillo llegue hasta el borde inferior.
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  // El formulario queda arriba y el panel amarillo pegado abajo.
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      children: [
                        const SizedBox(height: 28),
                        const LogoUniRide(),
                        const SizedBox(height: 14),
                        const TituloMarca(),
                        const SizedBox(height: 22),

                        // Tarjeta blanca con el formulario de acceso.
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.symmetric(horizontal: 20),
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                          decoration: BoxDecoration(
                            color: UniColors.blanco,
                            borderRadius: BorderRadius.circular(26),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x26000000),
                                blurRadius: 22,
                                offset: Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _CampoTexto(
                                controller: _correoController,
                                etiqueta: 'CORREO INSTITUCIONAL',
                                hint: 'nombre.apellido@uts.edu.co',
                                icono: Icons.mail_outline_rounded,
                                teclado: TextInputType.emailAddress,
                              ),
                              const SizedBox(height: 16),
                              _CampoTexto(
                                controller: _claveController,
                                etiqueta: 'CONTRASEÑA',
                                hint: '••••••••',
                                icono: Icons.lock_outline_rounded,
                                obscure: _ocultarClave,
                                onOjo: () =>
                                    setState(() => _ocultarClave = !_ocultarClave),
                                onSubmit: _ingresar,
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _olvideClave,
                                  child: const Text(
                                    '¿Olvidaste tu contraseña?',
                                    style: TextStyle(
                                      color: UniColors.azul,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.verified_user_outlined,
                                      size: 16, color: UniColors.verde),
                                  const SizedBox(width: 6),
                                  const Expanded(
                                    child: Text(
                                      'Plataforma exclusiva para estudiantes · solo correos $kDominioInstitucional',
                                      style: TextStyle(
                                        color: UniColors.textoSuave,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 18),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: BotonUniRide(
                            texto: 'INICIAR SESIÓN',
                            icono: Icons.login_rounded,
                            cargando: _cargando,
                            onPressed: _ingresar,
                          ),
                        ),

                        const SizedBox(height: 22),
                      ],
                    ),

                    // Panel inferior amarillo con el enlace de registro.
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.fromLTRB(
                          24, 22, 24, 28 + MediaQuery.paddingOf(context).bottom),
                      decoration: const BoxDecoration(
                        color: UniColors.amarillo,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(30),
                        ),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            '¿No tienes una cuenta?',
                            style: TextStyle(
                              color: UniColors.azulOscuro,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          BotonUniRide(
                            texto: 'REGISTRARSE',
                            fondo: UniColors.azulOscuro,
                            colorTexto: UniColors.amarillo,
                            icono: Icons.person_add_alt_1_rounded,
                            onPressed: _irARegistro,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Campo de texto con etiqueta, icono y botón de mostrar/ocultar.
class _CampoTexto extends StatelessWidget {
  const _CampoTexto({
    required this.controller,
    required this.etiqueta,
    required this.hint,
    required this.icono,
    this.obscure = false,
    this.onOjo,
    this.onSubmit,
    this.teclado,
  });

  final TextEditingController controller;
  final String etiqueta;
  final String hint;
  final IconData icono;
  final bool obscure;
  final VoidCallback? onOjo;
  final VoidCallback? onSubmit;
  final TextInputType? teclado;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: teclado,
      textInputAction:
          onSubmit != null ? TextInputAction.done : TextInputAction.next,
      onSubmitted: onSubmit == null ? null : (String _) => onSubmit!(),
      style: const TextStyle(
        color: UniColors.texto,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: etiqueta,
        hintText: hint,
        prefixIcon: Icon(icono, color: UniColors.azul, size: 20),
        suffixIcon: onOjo == null
            ? null
            : IconButton(
                onPressed: onOjo,
                icon: Icon(
                  obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: UniColors.textoSuave,
                  size: 20,
                ),
              ),
      ),
    );
  }
}
