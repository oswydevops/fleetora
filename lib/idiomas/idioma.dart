// Idiomas de la app. El español es el idioma base: los textos se escriben en español
// en el código y cada paquete de idioma (assets/idiomas/<código>.json) los traduce:
//   { "Guardar cambios": "Save changes", "Llamada a {tel}": "Call {tel}" }
// Para añadir un idioma: crear su JSON y sumarlo a [kIdiomas].
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Código -> nombre del idioma en su propia lengua.
const kIdiomas = {'es': 'Español', 'en': 'English', 'fr': 'Français'};

Map<String, String> _catalogo = const {};
String _actual = 'es';

/// Idioma cargado ahora mismo.
String get idiomaActual => _actual;
Locale get localeActual => Locale(_actual);

/// Carga el paquete del idioma (el español no necesita paquete).
Future<void> cargarIdioma(String codigo) async {
  if (!kIdiomas.containsKey(codigo)) codigo = 'es';
  if (codigo == 'es') {
    _catalogo = const {};
  } else {
    final texto = await rootBundle.loadString('assets/idiomas/$codigo.json');
    _catalogo = (jsonDecode(texto) as Map<String, dynamic>).map((k, v) => MapEntry(k, '$v'));
  }
  _actual = codigo;
}

/// Traduce un texto escrito en español. Si no hay traducción, se queda en español.
/// Los datos variables van entre llaves: tr('Llamada a {tel}', {'tel': telefono}).
/// Si la misma palabra tiene dos sentidos, se añade un contexto tras '@' que no se
/// muestra: tr('Estado@division') es "State" y tr('Estado') es "Status".
String tr(String texto, [Map<String, Object?> datos = const {}]) {
  var t = _catalogo[texto] ?? texto.split('@').first;
  for (final e in datos.entries) {
    t = t.replaceAll('{${e.key}}', '${e.value}');
  }
  return t;
}

/// Idioma inicial: el del teléfono si la app lo tiene; si no, español.
String idiomaDelSistema() {
  final codigo = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  return kIdiomas.containsKey(codigo) ? codigo : 'es';
}

/// Hace que el widget que la llama se redibuje cuando cambia el idioma.
/// Necesario en los widgets `const`, que Flutter no vuelve a construir por sí solos.
void escucharIdioma(BuildContext context) => Localizations.localeOf(context);
