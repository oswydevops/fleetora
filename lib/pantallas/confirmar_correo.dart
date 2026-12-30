// Confirmar el correo de la cuenta. Solo un correo confirmado sirve para recuperar la contraseña.
import 'package:material_ui/material_ui.dart';

import '../datos/almacen.dart';
import '../datos/cuentas.dart';
import '../idiomas/idioma.dart';
import '../tema.dart';
import '../widgets/barras.dart';
import '../widgets/comunes.dart';
import 'perfil_editar.dart';

/// Tarjeta que recuerda lo que falta: confirmar el correo o, si es el Propietario, añadirlo.
/// No ocupa sitio cuando está todo hecho.
class AvisoCorreo extends StatelessWidget {
  const AvisoCorreo({super.key});

  Future<void> _confirmar(BuildContext context) async {
    if (await intentar(context, cuentas.enviarConfirmacion) && context.mounted) {
      abrir(context, const PantallaConfirmarCorreo());
    }
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final u = cuentas.usuarioActual;
    if (u == null || u.correoConfirmado) return const SizedBox.shrink();
    if (u.correo != null) {
      return Tarjeta(
        borde: C.ambar,
        alTocar: () => _confirmar(context),
        child: const Fila(
          icono: Icons.mark_email_unread_outlined,
          color: C.ambar,
          titulo: 'Confirma tu correo',
          detalle: 'Lo necesitas para recuperar la contraseña. Toca para recibir un código.',
          fin: Icon(Icons.chevron_right, color: C.gris),
        ),
      );
    }
    // Al chofer le da un código su empresa; al Propietario nadie.
    if (u.rol != Rol.propietario) return const SizedBox.shrink();
    return Tarjeta(
      borde: C.ambar,
      alTocar: () => abrir(context, EditarPerfil(almacen.admin, barra: const BarraAdmin(4))),
      child: const Fila(
        icono: Icons.mail_outline,
        color: C.ambar,
        titulo: 'Añade tu correo',
        detalle: 'Sin él no podrás recuperar la contraseña si la olvidas.',
        fin: Icon(Icons.chevron_right, color: C.gris),
      ),
    );
  }
}

class PantallaConfirmarCorreo extends StatefulWidget {
  const PantallaConfirmarCorreo({super.key});

  @override
  State<PantallaConfirmarCorreo> createState() => _PantallaConfirmarCorreoState();
}

class _PantallaConfirmarCorreoState extends State<PantallaConfirmarCorreo> {
  final _codigo = TextEditingController();

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _confirmar() async {
    if (!await intentar(context, () => cuentas.confirmarCorreo(_codigo.text)) || !mounted) return;
    aviso(context, 'Correo confirmado');
    volver(context);
  }

  Future<void> _reenviar() async {
    if (await intentar(context, cuentas.enviarConfirmacion) && mounted) aviso(context, 'Código enviado');
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Confirmar correo',
      subtitulo: cuentas.usuarioActual?.correo ?? '',
      atras: true,
      contenido: (context) => [
        const Tarjeta(
          child: Fila(
            icono: Icons.mail_outline,
            titulo: 'Te enviamos un código',
            detalle: 'Vale 1 hora. Si no lo ves, revisa la carpeta de spam.',
          ),
        ),
        CampoCodigo('Código', control: _codigo, alEnviar: _confirmar),
        BotonPrincipal('Confirmar', _confirmar, icono: Icons.check),
        BotonSecundario('Enviar otro código', _reenviar),
      ],
    );
  }
}
