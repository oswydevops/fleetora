// Pantallas de acceso: Bienvenida, Iniciar sesión y Recuperar contraseña.
import 'package:material_ui/material_ui.dart';

import '../datos/almacen.dart';
import '../datos/cuentas.dart';
import '../idiomas/idioma.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/dibujos.dart';
import '../widgets/perfil.dart';
import 'activar.dart';
import 'admin/panel.dart';
import 'chofer/inicio.dart';
import 'registro.dart';

/// Abre el panel del Propietario o el inicio del chofer, según quién tenga la sesión.
void entrarSegunRol(BuildContext context) {
  final u = cuentas.usuarioActual;
  if (u == null) return irA(context, const PantallaBienvenida());
  irA(context, u.rol == Rol.propietario ? const AdDashboard() : const ChInicio());
}

/// Cierra la sesión y vuelve a la Bienvenida.
Future<void> cerrarSesion(BuildContext context) async {
  final pendientes = almacen.nube?.cola.length ?? 0;
  if (pendientes > 0) {
    final si = await confirmar(
      context,
      titulo: 'Hay cambios sin enviar',
      mensaje: tr('Si cierras la sesión ahora se perderán {n} cambios que aún no llegaron al servidor.', {
        'n': pendientes,
      }),
      accion: 'Cerrar sesión',
    );
    if (!si || !context.mounted) return;
  }
  if (await intentar(context, cuentas.cerrarSesion) && context.mounted) irA(context, const PantallaBienvenida());
}

// ------------------------------------------------------------------ Bienvenida

class PantallaBienvenida extends StatefulWidget {
  const PantallaBienvenida({super.key});

  @override
  State<PantallaBienvenida> createState() => _PantallaBienvenidaState();
}

class _PantallaBienvenidaState extends State<PantallaBienvenida> with SingleTickerProviderStateMixin {
  final _camion = GlobalKey<CamionAnimadoState>();

  /// Los textos y botones aparecen uno tras otro al abrir la app.
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  /// Mientras el camión sale, se ignoran más toques.
  bool _saliendo = false;

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  /// El camión arranca y se va; entonces entra la pantalla elegida. Al volver, el camión regresa.
  Future<void> _ir(Widget pantalla) async {
    if (_saliendo) return;
    setState(() => _saliendo = true);
    await _camion.currentState?.partir();
    if (!mounted) return;
    await Navigator.of(context).push(rutaSuave<void>(pantalla));
    if (!mounted) return;
    setState(() => _saliendo = false);
    _camion.currentState?.entrar();
  }

  /// Aparece subiendo un poco, con un retraso según su posición.
  Widget _aparece(int orden, Widget hijo) {
    final inicio = (orden * 0.09).clamp(0.0, 0.6);
    final curva = CurvedAnimation(
      parent: _intro,
      curve: Interval(inicio, inicio + 0.4, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curva,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(curva),
        child: hijo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      contenido: (context) => [
        _aparece(
          0,
          Row(
            children: [
              Expanded(child: Text(kMarca, style: estilo(14, FontWeight.w700, C.naranja).copyWith(letterSpacing: 3))),
              const SelectorIdioma(compacto: true),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _aparece(1, Text(tr('Cada viaje bajo control.'), style: estilo(38, FontWeight.w700).copyWith(height: 1.05))),
        _aparece(
          2,
          const TextoGris('Gestiona tu flota de camiones, tus choferes y cada viaje desde el móvil.', tamano: 15),
        ),
        CamionAnimado(key: _camion),
        _aparece(4, BotonPrincipal('Iniciar sesión', () => _ir(const PantallaLogin()), icono: Icons.login)),
        _aparece(5, BotonSecundario('Crear empresa', () => _ir(const PantallaRegistro()), icono: Icons.business)),
        _aparece(
          6,
          BotonSecundario(
            'Tengo un código de activación',
            () => _ir(const PantallaActivar()),
            icono: Icons.vpn_key_outlined,
          ),
        ),
        _aparece(7, const TextoGris('Los choferes se unen con el código que les da su empresa.', centrado: true)),
      ],
    );
  }
}

// ------------------------------------------------------------------ Iniciar sesión

class PantallaLogin extends StatefulWidget {
  const PantallaLogin({super.key});

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final _usuario = TextEditingController();
  final _clave = TextEditingController();

  /// Cuentas de la demostración sin servidor (--dart-define=DEMO=true).
  static const _pruebas = [
    ('Laura · Propietario', 'laura.mendez@transcaribe.example'),
    ('Ana · chofer', '+5355550107'),
    ('Carlos · chofer', '+5355550108'),
    ('Marta · desactivada', '+5355550110'),
  ];

  @override
  void dispose() {
    _usuario.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_usuario.text.trim().isEmpty || _clave.text.isEmpty) {
      aviso(context, 'Escribe tu teléfono o correo y tu contraseña');
      return;
    }
    final ok = await intentar(context, () => cuentas.iniciarSesion(_usuario.text, _clave.text));
    if (ok && mounted) entrarSegunRol(context);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Iniciar sesión',
      subtitulo: 'Propietarios y choferes entran aquí',
      atras: true,
      contenido: (context) => [
        Campo(
          'Teléfono o correo',
          control: _usuario,
          ayuda: '+53 5 555 0107 · nombre@empresa.com',
          teclado: TextInputType.emailAddress,
        ),
        CampoClave('Contraseña', control: _clave, alEnviar: _entrar),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => abrir(context, const PantallaRecuperar()),
            child: Text(tr('¿Olvidaste tu contraseña?'), style: estilo(14, FontWeight.w600, C.naranja)),
          ),
        ),
        BotonPrincipal('Entrar', _entrar, icono: Icons.login),
        if (cuentas is ServicioCuentasLocal)
          Tarjeta(
            relleno: 12,
            child: Bloque([
              const TextoGris('Cuentas de prueba · contraseña demo1234'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in _pruebas)
                    ActionChip(
                      label: Text(tr(p.$1), style: estilo(12, FontWeight.w600)),
                      backgroundColor: C.campo,
                      onPressed: () => setState(() {
                        _usuario.text = p.$2;
                        _clave.text = 'demo1234';
                      }),
                    ),
                ],
              ),
            ]),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------------ Recuperar contraseña

class PantallaRecuperar extends StatefulWidget {
  const PantallaRecuperar({super.key});

  @override
  State<PantallaRecuperar> createState() => _PantallaRecuperarState();
}

class _PantallaRecuperarState extends State<PantallaRecuperar> {
  static const _porCorreo = 'Por correo';
  static const _conCodigo = 'Tengo un código';

  String _pestana = _porCorreo;
  final _correo = TextEditingController();
  final _codigo = TextEditingController();
  final _clave = TextEditingController();
  final _clave2 = TextEditingController();
  bool _enviado = false;

  @override
  void dispose() {
    for (final t in [_correo, _codigo, _clave, _clave2]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!correoValido(_correo.text)) {
      aviso(context, kErrorCorreo);
      return;
    }
    final ok = await intentar(context, () => cuentas.pedirRestablecimiento(_correo.text));
    if (!ok || !mounted) return;
    // No se dice si el correo existe.
    setState(() {
      _enviado = true;
      _pestana = _conCodigo;
    });
  }

  Future<void> _restablecer() async {
    final error = validarClave(_clave.text, _clave2.text);
    if (error != null) {
      aviso(context, error);
      return;
    }
    final ok = await intentar(context, () => cuentas.restablecerClave(codigo: _codigo.text, clave: _clave.text));
    if (ok && mounted) {
      aviso(context, 'Contraseña cambiada. Ya puedes iniciar sesión');
      volver(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Recuperar contraseña',
      subtitulo: _pestana == _porCorreo ? 'Te enviaremos un código' : 'Escribe el código y tu contraseña nueva',
      atras: true,
      contenido: (context) => [
        Pastillas(const [_porCorreo, _conCodigo], elegida: _pestana, alElegir: (p) => setState(() => _pestana = p)),
        if (_pestana == _porCorreo) ...[
          const Tarjeta(
            child: Fila(
              icono: Icons.mail_outline,
              titulo: 'Escribe el correo de tu cuenta.',
              detalle: 'Tiene que ser un correo que ya confirmaste en la app.',
            ),
          ),
          Campo('Correo', control: _correo, ayuda: 'nombre@empresa.com', teclado: TextInputType.emailAddress),
          BotonPrincipal('Enviar código', _enviar),
          const TextoGris('¿Eres chofer? Pide a tu empresa un código de restablecimiento.', centrado: true),
        ] else ...[
          if (_enviado)
            const Tarjeta(
              borde: C.verde,
              child: Fila(
                icono: Icons.mark_email_read_outlined,
                color: C.verde,
                titulo: 'Revisa tu correo',
                detalle:
                    'Si es de una cuenta y está confirmado, te llegará un código que vale 1 hora. '
                    'Mira también la carpeta de spam.',
              ),
            )
          else
            const Tarjeta(
              child: Fila(
                icono: Icons.vpn_key_outlined,
                titulo: 'Código de restablecimiento',
                detalle: 'Te lo da tu empresa desde tu ficha de chofer. Vale 24 horas y una sola vez.',
              ),
            ),
          CampoCodigo('Código', control: _codigo),
          CampoClave('Nueva contraseña', control: _clave),
          CampoClave('Repetir contraseña', control: _clave2, alEnviar: _restablecer),
          BotonPrincipal('Cambiar contraseña', _restablecer, icono: Icons.check),
        ],
      ],
    );
  }
}
