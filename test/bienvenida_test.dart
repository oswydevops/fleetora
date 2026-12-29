import 'package:fleetora/pantallas/acceso.dart';
import 'package:fleetora/widgets/dibujos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('El camión entra, voltea, sale al tocar un botón y vuelve al regresar', (t) async {
    await t.binding.setSurfaceSize(const Size(600, 1000));
    await t.pumpWidget(const MaterialApp(home: PantallaBienvenida()));
    final camion = t.state<CamionAnimadoState>(find.byType(CamionAnimado));
    double x() => camion.posicion;

    // Entra desde la izquierda.
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(x(), lessThan(0));
    await t.pumpAndSettle();
    expect(x(), 0);

    // Al tocar "Iniciar sesión" el camión se va por la derecha y entra la pantalla de login.
    await t.ensureVisible(find.text('Iniciar sesión'));
    await t.pumpAndSettle();
    await t.tap(find.text('Iniciar sesión'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(x(), greaterThan(0));
    expect(find.text('Teléfono o correo'), findsNothing); // aún no: primero sale el camión
    await t.pumpAndSettle();
    expect(find.text('Teléfono o correo'), findsOneWidget);

    // Al volver, el camión regresa a su sitio.
    t.state<NavigatorState>(find.byType(Navigator)).pop();
    await t.pumpAndSettle();
    expect(find.text('Tengo un código de activación'), findsOneWidget);
    expect(x(), 0);
  });
}
