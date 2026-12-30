// Punto de entrada de la aplicación.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'datos/almacen.dart';
import 'datos/cuentas.dart';
import 'datos/cuentas_nube.dart';
import 'datos/nube.dart';
import 'datos/push.dart';
import 'datos/servidor.dart';
import 'idiomas/idioma.dart';
import 'pantallas/acceso.dart';
import 'pantallas/admin/panel.dart';
import 'pantallas/avisos.dart';
import 'pantallas/chofer/inicio.dart';
import 'tema.dart';
import 'widgets/comunes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // La demostración sin servidor: flutter run --dart-define=DEMO=true
  if (!const bool.fromEnvironment('DEMO')) {
    final servidor = await ServidorSupabase.conectar();
    final deNube = ServicioCuentasNube(servidor);
    cuentas = deNube;
    almacen.nube = Nube(servidor, deNube, almacen)
      ..alAvisar = _avisar
      ..alExpulsar = () {
        _navegador.currentState?.pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => const PantallaBienvenida()),
          (_) => false,
        );
        _avisar('Tu sesión se cerró. Vuelve a entrar');
      };
  }
  // Recupera los datos guardados en el teléfono y el idioma elegido.
  await almacen.cargar();
  final push = almacen.nube == null ? null : await PushFirebase.conectar();
  almacen.nube?.push = push;
  if (cuentas.usuarioActual == null) almacen.nube?.olvidarMovil();
  almacen.nube?.arrancar();
  unawaited(almacen.nube?.sincronizar() ?? Future.value());
  runApp(const FleetoraApp());
  WidgetsBinding.instance.addPostFrameCallback((_) => push?.alTocar(_abrirAviso));
}

/// Se tocó una notificación: se trae lo último y se abre su viaje o, si ya no está, la lista.
Future<void> _abrirAviso(String id) async {
  if (cuentas.usuarioActual == null) return;
  await almacen.nube?.sincronizar();
  final aviso = almacen.avisos.where((a) => a.id == id).firstOrNull;
  final contexto = _navegador.currentContext;
  if (cuentas.usuarioActual == null || contexto == null || !contexto.mounted) return;
  abrir(contexto, (aviso == null ? null : destinoDe(aviso)) ?? const PantallaAvisos());
}

final _navegador = GlobalKey<NavigatorState>();
final _mensajes = GlobalKey<ScaffoldMessengerState>();

/// Mensaje que no depende de ninguna pantalla (lo usa la sincronización).
void _avisar(String mensaje) => _mensajes.currentState
  ?..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
      content: Text(tr(mensaje), style: estilo(14)),
      backgroundColor: C.campo,
    ),
  );

class FleetoraApp extends StatefulWidget {
  const FleetoraApp({super.key});

  @override
  State<FleetoraApp> createState() => _FleetoraAppState();
}

class _FleetoraAppState extends State<FleetoraApp> {
  // Si la app se cierra o pasa a segundo plano, se guarda al momento.
  late final _ciclo = AppLifecycleListener(
    onResume: () => almacen.nube?.sincronizarPronto(),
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
        navigatorKey: _navegador,
        scaffoldMessengerKey: _mensajes,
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
