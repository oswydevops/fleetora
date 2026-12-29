// Barras de navegación inferiores del administrador y del chofer.
import 'package:material_ui/material_ui.dart';

import '../pantallas/admin/ajustes.dart';
import '../pantallas/admin/flota.dart';
import '../pantallas/admin/mapa.dart';
import '../pantallas/admin/panel.dart';
import '../pantallas/admin/viajes.dart';
import '../pantallas/chofer/inicio.dart';
import '../pantallas/chofer/perfil.dart';
import '../pantallas/chofer/viaje.dart';
import '../idiomas/idioma.dart';
import '../tema.dart';
import 'comunes.dart';

class _Destino {
  const _Destino(this.icono, this.texto, this.pantalla);
  final IconData icono;
  final String texto;
  final Widget Function() pantalla;
}

class BarraAdmin extends StatelessWidget {
  const BarraAdmin(this.actual, {super.key});
  final int actual;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return _Barra(actual, [
      _Destino(Icons.home_outlined, 'Panel', () => const AdDashboard()),
      _Destino(Icons.format_list_bulleted, 'Viajes', () => const AdViajes()),
      _Destino(Icons.place_outlined, 'Mapa', () => const AdMapa()),
      _Destino(Icons.local_shipping_outlined, 'Flota', () => const AdCamiones()),
      _Destino(Icons.more_horiz, 'Más', () => const AdMas()),
    ]);
  }
}

class BarraChofer extends StatelessWidget {
  const BarraChofer(this.actual, {super.key});
  final int actual;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return _Barra(actual, [
      _Destino(Icons.home_outlined, 'Inicio', () => const ChInicio()),
      _Destino(Icons.format_list_bulleted, 'Viajes', () => const ChViajes()),
      _Destino(Icons.navigation_outlined, 'Ruta', () => const ChRuta()),
      _Destino(Icons.history, 'Historial', () => const ChHistorial()),
      _Destino(Icons.person_outline, 'Perfil', () => const ChPerfil()),
    ]);
  }
}

class _Barra extends StatelessWidget {
  const _Barra(this.actual, this.destinos);
  final int actual;
  final List<_Destino> destinos;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return SafeArea(
      child: Container(
        height: 68,
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        decoration: BoxDecoration(
          color: C.tarjeta,
          border: Border.all(color: C.borde),
          borderRadius: BorderRadius.circular(26),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (var i = 0; i < destinos.length; i++)
              InkWell(
                onTap: () => irA(context, destinos[i].pantalla()),
                child: SizedBox(
                  width: 62,
                  height: 52,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(destinos[i].icono, size: 22, color: i == actual ? C.naranja : C.gris),
                      Text(tr(destinos[i].texto), style: estilo(11, FontWeight.w600, i == actual ? C.naranja : C.gris)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
