// Coordenadas de las ciudades que usan los viajes. Mientras no haya backend con
// geocodificación, el origen/destino se ubica por la ciudad (lo que va antes de la coma).
import 'package:latlong2/latlong.dart';

/// Centro aproximado de Cuba, para cuando no hay nada que mostrar.
const centroCuba = LatLng(21.9, -79.5);

const _ciudades = <String, LatLng>{
  'la habana': LatLng(23.1136, -82.3666),
  'habana': LatLng(23.1136, -82.3666),
  'artemisa': LatLng(22.8133, -82.7633),
  'san jose de las lajas': LatLng(22.9614, -82.1511),
  'pinar del rio': LatLng(22.4175, -83.6981),
  'nueva gerona': LatLng(21.8833, -82.8000),
  'matanzas': LatLng(23.0411, -81.5775),
  'varadero': LatLng(23.1544, -81.2440),
  'cardenas': LatLng(23.0381, -81.2050),
  'cienfuegos': LatLng(22.1461, -80.4436),
  'santa clara': LatLng(22.4069, -79.9647),
  'trinidad': LatLng(21.8022, -79.9842),
  'sancti spiritus': LatLng(21.9297, -79.4425),
  'ciego de avila': LatLng(21.8400, -78.7619),
  'moron': LatLng(22.1096, -78.6275),
  'camaguey': LatLng(21.3808, -77.9169),
  'las tunas': LatLng(20.9617, -76.9511),
  'holguin': LatLng(20.8872, -76.2631),
  'bayamo': LatLng(20.3792, -76.6433),
  'manzanillo': LatLng(20.3434, -77.1167),
  'santiago de cuba': LatLng(20.0247, -75.8219),
  'guantanamo': LatLng(20.1444, -75.2092),
  'baracoa': LatLng(20.3467, -74.4958),
};

String _normalizar(String texto) {
  const con = 'áéíóúüñ';
  const sin = 'aeiouun';
  final minus = texto.trim().toLowerCase();
  final b = StringBuffer();
  for (final ch in minus.split('')) {
    final i = con.indexOf(ch);
    b.write(i >= 0 ? sin[i] : ch);
  }
  return b.toString();
}

/// "La Habana, Almacén Central" -> coordenadas de La Habana. Null si no se conoce.
LatLng? ubicacionDe(String texto) => _ciudades[_normalizar(texto.split(',').first)];
