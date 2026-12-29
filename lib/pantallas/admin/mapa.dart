// Pantalla: Mapa de flota. El mapa es real; las posiciones de los camiones son de
// ejemplo hasta que el backend reciba el GPS de los choferes.
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../datos/almacen.dart';
import '../../idiomas/idioma.dart';
import '../../tema.dart';
import '../../widgets/barras.dart';
import '../../widgets/comunes.dart';
import '../../widgets/mapa.dart';
import 'viajes.dart';

class AdMapa extends StatefulWidget {
  const AdMapa({super.key});

  @override
  State<AdMapa> createState() => _AdMapaState();
}

class _AdMapaState extends State<AdMapa> {
  String _filtro = 'Todos (3)';

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final demo = almacen.flotaDemo;
    final camiones = <PuntoMapa>[
      if (demo) ...[
        const PuntoMapa(LatLng(22.5283, -81.1286), '204', C.naranja), // Autopista, cerca de Jagüey Grande
        if (_filtro == 'Todos (3)') const PuntoMapa(LatLng(23.1394, -81.2861), '412', C.ambar), // Varadero
      ],
    ];
    return Scaffold(
      bottomNavigationBar: const BarraAdmin(2),
      body: LayoutBuilder(
        builder: (context, medidas) => Stack(
          children: [
            MapaFleetora(
              alto: null,
              redondeado: false,
              interactivo: true,
              camiones: camiones,
              // Deja libre la zona de los filtros (arriba) y de la ficha (abajo).
              margen: EdgeInsets.fromLTRB(48, 110, 48, medidas.maxHeight * .5 + 20),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Pastillas(
                      const ['Todos (3)', 'En curso', 'Con incidencia'],
                      elegida: _filtro,
                      alElegir: (f) => setState(() => _filtro = f),
                    ),
                    const Spacer(),
                    demo ? _ficha(context) : _sinGps(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Empresas nuevas: todavía no hay camiones enviando su posición.
  Widget _sinGps() => const Tarjeta(
    child: Fila(
      icono: Icons.gps_off,
      titulo: 'Aún no hay camiones con GPS',
      detalle: 'Las posiciones aparecerán cuando tus choferes inicien viajes.',
    ),
  );

  Widget _ficha(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
      child: SingleChildScrollView(
        child: Tarjeta(
          child: Bloque(espacio: 10, [
            const Fila(
              titulo: 'TRK-204 · Ana Gómez',
              detalle: 'TRP-0142 · La Habana → Santa Clara',
              fin: Etiqueta('En curso', C.durazno),
            ),
            const Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [Etiqueta('En línea', C.verde), TextoGris('Capturada 10:42:11 · recibida 10:42:18')],
            ),
            Row(
              children: [
                Expanded(child: Text(tr('Última ubicación: hace 20 s'), style: estilo(13, FontWeight.w600))),
                TextButton(
                  onPressed: () => abrir(context, const AdDetalle('TRP-0142')),
                  child: Text(tr('Ver viaje'), style: estilo(14, FontWeight.w700, C.naranja)),
                ),
              ],
            ),
            const Divider(color: C.borde, height: 1),
            const Fila(inicial: '101', titulo: 'TRK-101 · Carlos Pérez', detalle: 'TRP-0144 · Asignado · sin GPS aún'),
            const Fila(
              inicial: '412',
              titulo: 'TRK-412 · Luis Ramos',
              detalle: 'Última posición hace 14 min',
              fin: Etiqueta('Posición antigua', C.ambar),
            ),
          ]),
        ),
      ),
    );
  }
}
