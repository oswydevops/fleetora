// Servicios de mapa: ruta por carretera, ubicación del teléfono y navegación externa.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

/// Teselas de OpenStreetMap (gratis, sin clave). Sus servidores son para uso moderado:
/// con muchos usuarios conviene un proveedor con plan propio (MapTiler, Stadia,
/// Mapbox…) y basta con cambiar esta URL.
const urlTeselas = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const paqueteApp = 'com.fleetora.fleetora';

/// Servidor de rutas OSRM. El público es solo para pruebas; en producción, uno propio.
const _servidorRutas = 'https://router.project-osrm.org';

class Ruta {
  const Ruta(this.puntos, this.metros, this.segundos, {this.aproximada = false});
  final List<LatLng> puntos;
  final double metros;

  /// Null cuando la ruta es aproximada (línea recta) y no hay estimación de tiempo.
  final double? segundos;

  /// true si no se pudo pedir la ruta real y se dibuja una línea recta.
  final bool aproximada;

  String get distanciaTexto => '${(metros / 1000).round()} km';

  String get duracionTexto {
    final s = segundos;
    if (s == null) return '—';
    final min = (s / 60).round();
    return min < 60 ? '$min min' : '${min ~/ 60} h ${(min % 60).toString().padLeft(2, '0')}';
  }
}

final _cacheRutas = <String, Future<Ruta>>{};

/// Ruta por carretera entre dos puntos. Si falla la red, devuelve una línea recta.
Future<Ruta> calcularRuta(LatLng desde, LatLng hasta) {
  final clave = '${desde.latitude},${desde.longitude};${hasta.latitude},${hasta.longitude}';
  return _cacheRutas.putIfAbsent(clave, () => _pedirRuta(desde, hasta));
}

Future<Ruta> _pedirRuta(LatLng desde, LatLng hasta) async {
  final uri = Uri.parse(
    '$_servidorRutas/route/v1/driving/'
    '${desde.longitude},${desde.latitude};${hasta.longitude},${hasta.latitude}'
    '?overview=full&geometries=geojson',
  );
  try {
    final r = await http.get(uri).timeout(const Duration(seconds: 10));
    if (r.statusCode == 200) {
      final json = jsonDecode(r.body) as Map<String, dynamic>;
      final rutas = json['routes'] as List?;
      if (rutas != null && rutas.isNotEmpty) {
        final ruta = rutas.first as Map<String, dynamic>;
        final coords = (ruta['geometry']['coordinates'] as List)
            .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
            .toList();
        return Ruta(coords, (ruta['distance'] as num).toDouble(), (ruta['duration'] as num).toDouble());
      }
    }
  } catch (_) {
    // Sin conexión o servidor caído: se usa la línea recta.
  }
  _cacheRutas.remove('${desde.latitude},${desde.longitude};${hasta.latitude},${hasta.longitude}');
  return Ruta([desde, hasta], _distancia(desde, hasta), null, aproximada: true);
}

double _distancia(LatLng a, LatLng b) => const Distance().as(LengthUnit.Meter, a, b);

/// Posición actual del teléfono, pidiendo permiso si hace falta. Null si no se puede.
Future<LatLng?> ubicacionActual() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) permiso = await Geolocator.requestPermission();
    if (permiso == LocationPermission.denied || permiso == LocationPermission.deniedForever) return null;
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
    );
    return LatLng(p.latitude, p.longitude);
  } catch (_) {
    return null;
  }
}

/// Abre la navegación giro a giro hacia [destino] en una app de mapas del teléfono
/// (Google Maps, OsmAnd, Maps.me, Apple Maps…). Devuelve false si no se pudo abrir.
Future<bool> abrirNavegacion(LatLng destino, {String etiqueta = 'Destino'}) async {
  final lat = destino.latitude, lng = destino.longitude;
  final nombre = Uri.encodeComponent(etiqueta);
  final intentos = <Uri>[
    if (defaultTargetPlatform == TargetPlatform.android) ...[
      Uri.parse('google.navigation:q=$lat,$lng&mode=d'),
      Uri.parse('geo:$lat,$lng?q=$lat,$lng($nombre)'),
    ],
    if (defaultTargetPlatform == TargetPlatform.iOS) ...[
      Uri.parse('comgooglemaps://?daddr=$lat,$lng&directionsmode=driving'),
      Uri.parse('https://maps.apple.com/?daddr=$lat,$lng&dirflg=d'),
    ],
    Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving'),
  ];
  for (final uri in intentos) {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return true;
    } catch (_) {
      // Ninguna app maneja este esquema: se prueba el siguiente.
    }
  }
  return false;
}
