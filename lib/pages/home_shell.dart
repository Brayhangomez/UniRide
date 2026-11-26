// Contenedor principal con la barra de navegación inferior del wireframe:
// Inicio | Buscar | Mis viajes | Perfil.

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/uniride_widgets.dart';
import 'buscar_viajes_page.dart';
import 'inicio_page.dart';
import 'mis_viajes_page.dart';
import 'perfil_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.usuario});

  final Usuario usuario;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _indice = 0;

  @override
  Widget build(BuildContext context) {
    final List<Widget> paginas = <Widget>[
      InicioPage(
        usuario: widget.usuario,
        alCambiarPestana: _irAPestana,
        activa: _indice == 0,
      ),
      BuscarViajesPage(usuario: widget.usuario, activa: _indice == 1),
      MisViajesPage(usuario: widget.usuario, activa: _indice == 2),
      PerfilPage(usuario: widget.usuario, activa: _indice == 3),
    ];

    return Scaffold(
      backgroundColor: UniColors.grisClaro,
      body: IndexedStack(index: _indice, children: paginas),
      bottomNavigationBar:
          BarraNavegacion(indiceActual: _indice, onCambio: _irAPestana),
    );
  }

  void _irAPestana(int indice) {
    if (indice == _indice) return;
    setState(() => _indice = indice);
  }
}
