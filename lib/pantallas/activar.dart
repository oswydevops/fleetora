// Pantalla: Activar cuenta de chofer con el código que le da su empresa.
// Paso 1: escribir el código. Paso 2: confirmar teléfono o correo, documento de identidad y domicilio
// (según el país de la empresa) y crear la contraseña.
import 'package:material_ui/material_ui.dart';

import '../datos/almacen.dart';
import '../datos/modelos.dart';
import '../datos/paises.dart';
import '../idiomas/idioma.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/perfil.dart';
import 'chofer/inicio.dart';

class PantallaActivar extends StatefulWidget {
  const PantallaActivar({super.key});

  @override
  State<PantallaActivar> createState() => _PantallaActivarState();
}

class _PantallaActivarState extends State<PantallaActivar> {
  final _codigo = TextEditingController();
  final _telefono = TextEditingController();
  final _correo = TextEditingController();
  final _clave = TextEditingController();
  final _clave2 = TextEditingController();
  final _documento = TextEditingController();
  Sede _domicilio = const Sede();

  /// Usuario del código, cuando ya se ha comprobado (paso 2).
  Usuario? _usuario;

  @override
  void dispose() {
    for (final t in [_codigo, _telefono, _correo, _clave, _clave2, _documento]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _comprobar() async {
    if (normalizarCodigo(_codigo.text).length != 6) {
      aviso(context, 'El código tiene 6 caracteres');
      return;
    }
    late Usuario u;
    final ok = await intentar(
      context,
      () async => u = await cuentas.validarCodigo(_codigo.text, TipoCodigo.activacion),
    );
    if (!ok || !mounted) return;
    setState(() {
      _usuario = u;
      _telefono.text = u.telefono ?? '';
      _correo.text = u.correo ?? '';
      _domicilio = domicilioInicial(cuentas.empresa(u.empresaId).sede);
    });
  }

  Future<void> _activar() async {
    final telefono = telefonoOVacio(_telefono.text, prefijo: _pais.prefijo);
    final correo = correoOVacio(_correo.text);
    final error =
        validarContacto(telefono: telefono, correo: correo) ??
        errorDatosChofer(_pais, _documento.text, _domicilio) ??
        validarClave(_clave.text, _clave2.text);
    if (error != null) {
      aviso(context, error);
      return;
    }
    final ok = await intentar(
      context,
      () => cuentas.activarCuenta(codigo: _codigo.text, telefono: telefono, correo: correo, clave: _clave.text),
    );
    if (!ok || !mounted) return;
    final yo = almacen.choferActual;
    almacen.guardarPerfil(yo, documento: normalizarDocumento(_documento.text), domicilio: _domicilio, foto: yo.foto);
    irA(context, const ChInicio());
    aviso(context, tr('¡Bienvenido, {nombre}! Tu cuenta ya está activa', {'nombre': almacen.choferActual.nombre}));
  }

  /// País de la empresa a la que se une: decide el documento, las provincias y el prefijo.
  Pais get _pais => pais(cuentas.empresa(_usuario!.empresaId).pais);

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final u = _usuario;
    return Pantalla(
      titulo: 'Activar cuenta',
      subtitulo: u == null ? 'Paso 1 de 2 · Código' : 'Paso 2 de 2 · Tus datos',
      atras: true,
      contenido: (context) => u == null ? _paso1() : _paso2(u),
    );
  }

  List<Widget> _paso1() => [
    const Tarjeta(
      child: Fila(
        icono: Icons.vpn_key_outlined,
        titulo: 'Escribe el código que te dio tu empresa',
        detalle: 'Son 6 letras y números, por ejemplo ABC-DEF. Vale 7 días.',
      ),
    ),
    CampoCodigo('Código de activación', control: _codigo, alEnviar: _comprobar),
    BotonPrincipal('Continuar', _comprobar, icono: Icons.arrow_forward),
  ];

  List<Widget> _paso2(Usuario u) => [
    Tarjeta(
      borde: C.naranja,
      child: Fila(
        icono: Icons.business,
        titulo: tr('Te unes a {empresa} como chofer', {'empresa': cuentas.empresa(u.empresaId).nombre}),
        detalle: u.nombre,
      ),
    ),
    const Seccion('Con qué vas a entrar'),
    const TextoGris('Confirma tu teléfono o tu correo (al menos uno). Lo usarás para iniciar sesión.'),
    Campo('Teléfono', control: _telefono, ayuda: '+53 5 555 0107', teclado: TextInputType.phone),
    Campo('Correo', control: _correo, ayuda: 'nombre@correo.com', teclado: TextInputType.emailAddress),
    const Seccion('Tus datos'),
    Campo(_pais.documento.etiqueta, control: _documento, ayuda: tr(_pais.documento.ayuda)),
    const TextoGris('Tu domicilio'),
    CamposSede(sede: _domicilio, domicilio: true, alCambiar: (d) => setState(() => _domicilio = d)),
    const Seccion('Crea tu contraseña'),
    CampoClave('Contraseña', control: _clave),
    CampoClave('Repetir contraseña', control: _clave2, alEnviar: _activar),
    BotonPrincipal('Activar mi cuenta', _activar, icono: Icons.check),
    BotonSecundario('Usar otro código', () => setState(() => _usuario = null)),
  ];
}
