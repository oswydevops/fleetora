// Punto de entrada de la aplicación.
import 'package:material_ui/material_ui.dart';

import 'datos/almacen.dart';
import 'datos/cuentas.dart';
import 'idiomas/idioma.dart';
import 'pantallas/acceso.dart';
import 'pantallas/admin/panel.dart';
import 'pantallas/chofer/inicio.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Recupera los datos guardados en el teléfono y el idioma elegido.
  await almacen.cargar();
  runApp(const FleetoraApp());
}

class FleetoraApp extends StatefulWidget {
  const FleetoraApp({super.key});

  @override
  State<FleetoraApp> createState() => _FleetoraAppState();
}

class _FleetoraAppState extends State<FleetoraApp> {
  // Si la app se cierra o pasa a segundo plano, se guarda al momento.
  late final _ciclo = AppLifecycleListener(
    onPause: almacen.guardarAhora,
    onHide: almacen.guardarAhora,
    onDetach: almacen.guardarAhora,
  );

  @override
  void initState() {
    super.initState();
    _ciclo;
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  /// Se decide una sola vez al abrir la app.
  late final Widget _inicio = switch (cuentas.usuarioActual?.rol) {
    Rol.propietario => const AdDashboard(),
    Rol.chofer => const ChInicio(),
    null => const PantallaBienvenida(),
  };

  @override
  Widget build(BuildContext context) {
    // Al cambiar de idioma cambia el locale y cada Pantalla se redibuja en su sitio.
    return ListenableBuilder(
      listenable: almacen,
      builder: (context, _) => MaterialApp(
        title: 'Fleetora',
        debugShowCheckedModeBanner: false,
        theme: temaFleetora(),
        locale: localeActual,
        supportedLocales: [for (final c in kIdiomas.keys) Locale(c)],
        // Textos propios de Material/Cupertino (calendarios, botones del sistema...) en el mismo idioma.
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // Si quedó una sesión abierta se entra directo; si no, la Bienvenida.
        home: _inicio,
      ),
    );
  }
}
