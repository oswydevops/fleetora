// Pantalla: Compartir invitación (código de activación) o código de restablecimiento.
// Se abre al guardar un chofer nuevo, con "Reenviar código" y con
// "Generar código de restablecimiento" en la ficha del chofer.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../datos/almacen.dart';
import '../../datos/cuentas.dart';
import '../../idiomas/idioma.dart';
import '../../tema.dart';
import '../../widgets/barras.dart';
import '../../widgets/comunes.dart';

class PantallaCompartirCodigo extends StatelessWidget {
  const PantallaCompartirCodigo(this.codigo, {super.key});
  final CodigoAcceso codigo;

  bool get _esActivacion => codigo.tipo == TipoCodigo.activacion;

  Usuario get _usuario => cuentas.usuario(codigo.usuarioId);

  String get _vence => _esActivacion ? fechaCorta(codigo.venceEn) : fechaHora(codigo.venceEn);

  /// Mensaje listo para enviar al chofer.
  String get mensaje {
    final datos = {
      'nombre': _usuario.nombre.split(' ').first,
      'empresa': cuentas.empresa(_usuario.empresaId).nombre,
      'codigo': codigo.visible,
      'fecha': _vence,
    };
    return _esActivacion
        ? tr(
            'Hola {nombre}, {empresa} te invita a Fleetora. Descarga la app, toca «Tengo un código de activación» '
            'y escribe: {codigo}. Vence el {fecha}.',
            datos,
          )
        : tr(
            'Hola {nombre}, tu código para crear una contraseña nueva en Fleetora es {codigo}. En «¿Olvidaste tu '
            'contraseña?» elige «Tengo un código». Vence el {fecha}.',
            datos,
          );
  }

  Future<void> _copiar(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: codigo.visible));
    if (context.mounted) aviso(context, 'Código copiado');
  }

  Future<void> _whatsapp(BuildContext context) async {
    // wa.me quiere el número solo con dígitos (con prefijo de país, sin "+").
    final numero = (_usuario.telefono ?? '').replaceAll(RegExp(r'\D'), '');
    final url = Uri.parse('https://wa.me/$numero?text=${Uri.encodeComponent(mensaje)}');
    final ok = await launchUrl(url, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && context.mounted) aviso(context, 'No se pudo abrir WhatsApp');
  }

  Future<void> _porCorreo(BuildContext context) async {
    if (await intentar(context, () => cuentas.enviarCodigo(codigo)) && context.mounted) {
      aviso(context, tr('Código enviado a {correo}', {'correo': _usuario.correo}));
    }
  }

  Future<void> _compartir() => SharePlus.instance.share(ShareParams(text: mensaje, subject: 'Fleetora'));

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final u = _usuario;
    return Pantalla(
      titulo: _esActivacion ? 'Compartir invitación' : 'Código de restablecimiento',
      subtitulo: u.nombre,
      atras: true,
      barra: const BarraAdmin(3),
      contenido: (context) => [
        Tarjeta(
          borde: C.naranja,
          relleno: 22,
          child: Column(
            spacing: 10,
            children: [
              TextoGris(_esActivacion ? 'Código de activación de' : 'Código para nueva contraseña de', centrado: true),
              Text(u.nombre, textAlign: TextAlign.center, style: estilo(18, FontWeight.w700)),
              SelectableText(
                codigo.visible,
                textAlign: TextAlign.center,
                style: estilo(44, FontWeight.w700, C.naranja).copyWith(letterSpacing: 6),
              ),
              Etiqueta(tr('Vence el {fecha}', {'fecha': _vence}), C.ambar),
              TextoGris(
                _esActivacion
                    ? 'Sirve una sola vez. Si lo pierde, usa «Reenviar código» y este dejará de valer.'
                    : 'Sirve una sola vez durante 24 horas.',
                centrado: true,
              ),
            ],
          ),
        ),
        BotonPrincipal('Copiar', () => _copiar(context), icono: Icons.copy),
        BotonSecundario('Compartir por WhatsApp', () => _whatsapp(context), icono: Icons.chat_outlined),
        if (almacen.nube != null && u.correo != null)
          BotonSecundario('Enviar por correo', () => _porCorreo(context), icono: Icons.mail_outline),
        BotonSecundario('Compartir…', _compartir, icono: Icons.share_outlined),
        const Seccion('Mensaje'),
        Tarjeta(child: Text(mensaje, style: estilo(14, FontWeight.w500))),
        BotonSecundario('Listo', () => volver(context)),
      ],
    );
  }
}
