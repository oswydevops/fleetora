// Mapa real (OpenStreetMap) con la ruta del viaje, camiones y la ubicación del chofer.
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../idiomas/idioma.dart';
import '../datos/lugares.dart';
import '../datos/modelos.dart';
import '../servicios/mapas.dart';
import '../tema.dart';

/// Un camión marcado en el mapa.
class PuntoMapa {
  const PuntoMapa(this.posicion, this.texto, this.color);
  final LatLng posicion;
  final String texto;
  final Color color;
}

class MapaFleetora extends StatelessWidget {
  const MapaFleetora({
    super.key,
    this.alto = 160,
    this.redondeado = true,
    this.interactivo = false,
    this.origen,
    this.destino,
    this.ruta = const [],
    this.camiones = const [],
    this.miUbicacion,
    this.margen = const EdgeInsets.all(36),
  });

  /// Null = ocupa todo el alto disponible.
  final double? alto;
  final bool redondeado;
  final bool interactivo;
  final LatLng? origen;
  final LatLng? destino;
  final List<LatLng> ruta;
  final List<PuntoMapa> camiones;
  final LatLng? miUbicacion;

  /// Espacio libre alrededor de lo que se encuadra (p. ej. para no quedar bajo una tarjeta).
  final EdgeInsets margen;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final encuadrar = <LatLng>[?origen, ?destino, ...ruta, ...camiones.map((c) => c.posicion)];
    final mapa = FlutterMap(
      // Cuando llega la ruta o cambian los camiones, se vuelve a encuadrar.
      key: ValueKey(Object.hashAll(encuadrar)),
      options: MapOptions(
        backgroundColor: const Color(0xFF19191C),
        initialCenter: encuadrar.isEmpty ? (miUbicacion ?? centroCuba) : encuadrar.first,
        initialZoom: encuadrar.isEmpty ? (miUbicacion == null ? 6.2 : 13) : 12,
        initialCameraFit: encuadrar.length > 1
            ? CameraFit.coordinates(coordinates: encuadrar, padding: margen, maxZoom: 15)
            : null,
        interactionOptions: InteractionOptions(
          flags: interactivo ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: urlTeselas,
          userAgentPackageName: paqueteApp,
          // Versión oscura de las teselas, a juego con el tema de la app.
          tileBuilder: darkModeTileBuilder,
        ),
        if (ruta.length > 1)
          PolylineLayer(
            polylines: [
              Polyline(points: ruta, strokeWidth: 10, color: C.naranja.withValues(alpha: .3)),
              Polyline(points: ruta, strokeWidth: 4.5, color: C.naranja),
            ],
          ),
        MarkerLayer(
          markers: [
            if (origen != null) Marker(point: origen!, width: 20, height: 20, child: _punto(C.texto, C.fondo)),
            if (destino != null) Marker(point: destino!, width: 26, height: 26, child: _punto(C.naranja, C.texto)),
            for (final c in camiones) Marker(point: c.posicion, width: 46, height: 46, child: _camion(c)),
            if (miUbicacion != null) Marker(point: miUbicacion!, width: 34, height: 34, child: _yo()),
          ],
        ),
        // Créditos obligatorios de los datos del mapa.
        ExpandableAttributionLayer(
          backgroundColor: C.tarjeta,
          foregroundColor: C.gris,
          expandedBuilder: (context) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: _credito('© colaboradores de OpenStreetMap', 'https://www.openstreetmap.org/copyright'),
          ),
        ),
      ],
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(redondeado ? 20 : 0),
      child: alto == null ? mapa : SizedBox(height: alto, width: double.infinity, child: mapa),
    );
  }

  Widget _credito(String texto, String url) => GestureDetector(
    onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
    child: Text(tr(texto), style: estilo(11, FontWeight.w600, C.texto)),
  );

  Widget _punto(Color relleno, Color borde) => DecoratedBox(
    decoration: BoxDecoration(
      color: relleno,
      shape: BoxShape.circle,
      border: Border.all(color: borde, width: 3),
      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6)],
    ),
  );

  Widget _camion(PuntoMapa c) => DecoratedBox(
    decoration: BoxDecoration(color: c.color.withValues(alpha: .22), shape: BoxShape.circle),
    child: Center(
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.color, shape: BoxShape.circle),
        child: Text(c.texto, style: estilo(11, FontWeight.w700, C.sobreNaranja)),
      ),
    ),
  );

  Widget _yo() => DecoratedBox(
    decoration: BoxDecoration(color: C.azul.withValues(alpha: .25), shape: BoxShape.circle),
    child: Center(
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: const Color(0xFF3D8BFF),
          shape: BoxShape.circle,
          border: Border.all(color: C.texto, width: 2.5),
        ),
      ),
    ),
  );
}

/// Ruta por carretera de un viaje, o null si no se conocen sus ciudades.
Future<Ruta>? rutaDeViaje(Viaje v) {
  final o = ubicacionDe(v.origen), d = ubicacionDe(v.destino);
  return o == null || d == null ? null : calcularRuta(o, d);
}

/// Mapa de un viaje: origen, destino y ruta por carretera (y, si se pide, dónde estoy).
class MapaViaje extends StatefulWidget {
  const MapaViaje(
    this.viaje, {
    super.key,
    this.alto = 160,
    this.interactivo = false,
    this.conMiUbicacion = false,
    this.camiones = const [],
  });

  final Viaje viaje;
  final double? alto;
  final bool interactivo;
  final bool conMiUbicacion;
  final List<PuntoMapa> camiones;

  @override
  State<MapaViaje> createState() => _MapaViajeState();
}

class _MapaViajeState extends State<MapaViaje> {
  late final Future<Ruta>? _ruta = rutaDeViaje(widget.viaje);
  LatLng? _yo;

  @override
  void initState() {
    super.initState();
    if (widget.conMiUbicacion) {
      ubicacionActual().then((p) {
        if (mounted && p != null) setState(() => _yo = p);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return FutureBuilder<Ruta>(
      future: _ruta,
      builder: (context, s) => MapaFleetora(
        alto: widget.alto,
        interactivo: widget.interactivo,
        origen: ubicacionDe(widget.viaje.origen),
        destino: ubicacionDe(widget.viaje.destino),
        ruta: s.data?.puntos ?? const [],
        camiones: widget.camiones,
        miUbicacion: _yo,
      ),
    );
  }
}
