// Colores y tema visual del prototipo.
import 'package:material_ui/material_ui.dart';

/// Nombre que aparece en la pantalla de inicio de sesión.
const String kMarca = 'FLEETORA';

abstract final class C {
  static const fondo = Color(0xFF141416);
  static const tarjeta = Color(0xFF1E1E21);
  static const campo = Color(0xFF27272B);
  static const borde = Color(0xFF333338);
  static const texto = Color(0xFFF5F5F6);
  static const gris = Color(0xFFA9A9B2);
  static const naranja = Color(0xFFFF6A2B);
  static const sobreNaranja = Color(0xFF1A0E08);
  static const verde = Color(0xFF6FDC9A);
  static const durazno = Color(0xFFFF9A63);
  static const ambar = Color(0xFFFFC861);
  static const rojo = Color(0xFFFF7B7B);
  static const azul = Color(0xFF8DB8FF);
  static const morado = Color(0xFFB8A2FF);
  static const cian = Color(0xFF7FD3E8);
  static const plata = Color(0xFFC3C3CB);
}

const degradadoPrimario = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFF8A3D), Color(0xFFFF5A1F)],
);

/// Atajo para crear estilos de texto.
TextStyle estilo(double tamano, [FontWeight peso = FontWeight.w500, Color color = C.texto]) {
  return TextStyle(fontFamily: 'Barlow', fontSize: tamano, fontWeight: peso, color: color);
}

ThemeData temaFleetora() {
  return ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Barlow',
    scaffoldBackgroundColor: C.fondo,
    colorScheme: const ColorScheme.dark(
      primary: C.naranja,
      onPrimary: C.sobreNaranja,
      surface: C.tarjeta,
      onSurface: C.texto,
    ),
  );
}
