// Piezas visuales que se repiten en las pantallas.
// Todos los textos que reciben estas piezas se traducen solos con tr() (ver idiomas/idioma.dart).

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/almacen.dart';
import '../datos/cuentas.dart';
import '../idiomas/idioma.dart';
import '../tema.dart';

// ---------------- Navegación ----------------
void abrir(BuildContext context, Widget pantalla) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => pantalla));
}

/// Abre una pantalla y borra las anteriores (barra inferior, login, etc.).
void irA(BuildContext context, Widget pantalla) {
  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => pantalla), (_) => false);
}

void volver(BuildContext context) => Navigator.of(context).maybePop();

/// Ruta que entra subiendo un poco y apareciendo (y sale al revés al volver).
Route<T> rutaSuave<T>(Widget pantalla) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 420),
  reverseTransitionDuration: const Duration(milliseconds: 300),
  pageBuilder: (_, _, _) => pantalla,
  transitionsBuilder: (_, animacion, _, hijo) {
    final curva = CurvedAnimation(parent: animacion, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: curva,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(curva),
        child: hijo,
      ),
    );
  },
);

void aviso(BuildContext context, String mensaje) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(tr(mensaje), style: estilo(14)),
        backgroundColor: C.campo,
      ),
    );
}

// ---------------- Estructura de pantalla ----------------
class Fondo extends StatelessWidget {
  const Fondo({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.topRight,
          radius: 0.9,
          colors: [Color(0x29FF5A1F), Color(0x00FF5A1F)],
        ),
      ),
      child: child,
    );
  }
}

/// Plantilla común. `contenido` se vuelve a construir cuando cambian los datos.
class Pantalla extends StatelessWidget {
  const Pantalla({
    super.key,
    this.titulo,
    this.subtitulo,
    this.atras = false,
    this.accion,
    this.barra,
    required this.contenido,
  });

  final String? titulo;
  final String? subtitulo;
  final bool atras;
  final Widget? accion;
  final Widget? barra;
  final List<Widget> Function(BuildContext context) contenido;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Scaffold(
      bottomNavigationBar: barra,
      body: Fondo(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: almacen,
            builder: (context, _) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [if (titulo != null) _encabezado(context), ...contenido(context)],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _encabezado(BuildContext context) {
    return Row(
      spacing: 12,
      children: [
        if (atras) BotonRedondo(Icons.arrow_back, () => volver(context), etiqueta: tr('Volver')),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(titulo!), style: estilo(22, FontWeight.w700)),
              if (subtitulo != null) Text(tr(subtitulo!), style: estilo(13, FontWeight.w500, C.gris)),
            ],
          ),
        ),
        ?accion,
      ],
    );
  }
}

class BotonRedondo extends StatelessWidget {
  const BotonRedondo(this.icono, this.alTocar, {super.key, required this.etiqueta});
  final IconData icono;
  final VoidCallback alTocar;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return IconButton(
      onPressed: alTocar,
      tooltip: tr(etiqueta),
      icon: Icon(icono, size: 20, color: C.texto),
      style: IconButton.styleFrom(backgroundColor: C.campo, fixedSize: const Size(44, 44)),
    );
  }
}

class Tarjeta extends StatelessWidget {
  const Tarjeta({super.key, required this.child, this.alTocar, this.borde = C.borde, this.relleno = 16});
  final Widget child;
  final VoidCallback? alTocar;
  final Color borde;
  final double relleno;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Material(
      color: C.tarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borde),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Padding(padding: EdgeInsets.all(relleno), child: child),
      ),
    );
  }
}

/// Columna alineada a la izquierda con separación.
class Bloque extends StatelessWidget {
  const Bloque(this.children, {super.key, this.espacio = 8});
  final List<Widget> children;
  final double espacio;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: espacio, children: children);
  }
}

class Etiqueta extends StatelessWidget {
  const Etiqueta(this.texto, this.color, {super.key});
  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(tr(texto), style: estilo(12, FontWeight.w600, color)),
    );
  }
}

class TextoGris extends StatelessWidget {
  const TextoGris(this.texto, {super.key, this.tamano = 12, this.centrado = false});
  final String texto;
  final double tamano;
  final bool centrado;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Text(
      tr(texto),
      textAlign: centrado ? TextAlign.center : TextAlign.start,
      style: estilo(tamano, FontWeight.w500, C.gris),
    );
  }
}

class Seccion extends StatelessWidget {
  const Seccion(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Text(tr(texto).toUpperCase(), style: estilo(12, FontWeight.w700, C.gris).copyWith(letterSpacing: 1));
  }
}

/// Tarjeta con filas "Etiqueta ........ valor".
class TablaDatos extends StatelessWidget {
  const TablaDatos(this.filas, {super.key});
  final Map<String, String> filas;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final lista = filas.entries.toList();
    return Tarjeta(
      child: Column(
        children: [
          for (var i = 0; i < lista.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                border: i == lista.length - 1 ? null : const Border(bottom: BorderSide(color: C.borde)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [
                  TextoGris(lista[i].key, tamano: 13),
                  Expanded(
                    child: Text(tr(lista[i].value), textAlign: TextAlign.right, style: estilo(13, FontWeight.w600)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Fila con icono (o avatar), título y subtítulo.
class Fila extends StatelessWidget {
  const Fila({
    super.key,
    this.icono,
    this.inicial,
    this.foto,
    required this.titulo,
    this.detalle,
    this.fin,
    this.color = C.naranja,
  });
  final IconData? icono;
  final String? inicial;

  /// Foto de perfil; si es null y hay [inicial], se muestran las iniciales.
  final Uint8List? foto;
  final String titulo;
  final String? detalle;
  final Widget? fin;
  final Color color;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Row(
      spacing: 12,
      children: [
        if (inicial != null) Avatar(inicial!, foto: foto),
        if (icono != null) Icon(icono, color: color, size: 22),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(titulo), style: estilo(14, FontWeight.w700)),
              if (detalle != null) TextoGris(detalle!),
            ],
          ),
        ),
        ?fin,
      ],
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.texto, {super.key, this.radio = 20, this.foto});
  final String texto;
  final double radio;
  final Uint8List? foto;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final f = foto;
    return CircleAvatar(
      radius: radio,
      backgroundColor: C.campo,
      backgroundImage: f == null ? null : MemoryImage(f),
      child: f != null ? null : Text(texto, style: estilo(radio * 0.7, FontWeight.w700, C.naranja)),
    );
  }
}

// ---------------- Botones ----------------
class BotonPrincipal extends StatelessWidget {
  const BotonPrincipal(this.texto, this.alTocar, {super.key, this.icono});
  final String texto;
  final VoidCallback alTocar;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: degradadoPrimario,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [BoxShadow(color: Color(0x59FF5A1F), blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: _BotonBase(texto: texto, icono: icono, color: C.sobreNaranja, fondo: Colors.transparent, alTocar: alTocar),
    );
  }
}

class BotonSecundario extends StatelessWidget {
  const BotonSecundario(this.texto, this.alTocar, {super.key, this.icono, this.color = C.texto});
  final String texto;
  final VoidCallback alTocar;
  final IconData? icono;
  final Color color;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return _BotonBase(texto: texto, icono: icono, color: color, fondo: C.campo, alTocar: alTocar);
  }
}

class _BotonBase extends StatelessWidget {
  const _BotonBase({required this.texto, required this.color, required this.fondo, required this.alTocar, this.icono});
  final String texto;
  final IconData? icono;
  final Color color;
  final Color fondo;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return TextButton(
      onPressed: alTocar,
      style: TextButton.styleFrom(
        backgroundColor: fondo,
        foregroundColor: color,
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (icono != null) Icon(icono, size: 20),
          Flexible(
            child: Text(tr(texto), textAlign: TextAlign.center, style: estilo(16, FontWeight.w700, color)),
          ),
        ],
      ),
    );
  }
}

/// Fila de "pastillas" para filtrar o elegir una opción.
class Pastillas extends StatelessWidget {
  const Pastillas(this.opciones, {super.key, required this.elegida, required this.alElegir, this.enVarias = false});
  final List<String> opciones;
  final String elegida;
  final ValueChanged<String> alElegir;

  /// true = salta de línea; false = se desliza hacia los lados.
  final bool enVarias;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final botones = [
      for (final o in opciones)
        GestureDetector(
          onTap: () => alElegir(o),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              gradient: o == elegida ? degradadoPrimario : null,
              color: o == elegida ? null : C.campo,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(tr(o), style: estilo(13, FontWeight.w600, o == elegida ? C.sobreNaranja : C.gris)),
          ),
        ),
    ];
    if (enVarias) return Wrap(spacing: 8, runSpacing: 8, children: botones);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(spacing: 6, children: botones),
    );
  }
}

// ---------------- Formularios ----------------
InputDecoration decoracionCampo({String? ayuda, IconData? icono, Widget? sufijo}) {
  OutlineInputBorder borde(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c),
  );
  return InputDecoration(
    hintText: ayuda == null ? null : tr(ayuda),
    hintStyle: estilo(15, FontWeight.w500, C.gris),
    prefixIcon: icono == null ? null : Icon(icono, color: C.gris),
    suffixIcon: sufijo,
    filled: true,
    fillColor: C.campo,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    enabledBorder: borde(C.borde),
    focusedBorder: borde(C.naranja),
    disabledBorder: borde(C.borde.withValues(alpha: .5)),
  );
}

class Campo extends StatelessWidget {
  const Campo(
    this.etiqueta, {
    super.key,
    this.control,
    this.ayuda,
    this.lineas = 1,
    this.teclado,
    this.oculto = false,
    this.soloLectura = false,
    this.alCambiar,
  });
  final String etiqueta;
  final TextEditingController? control;
  final ValueChanged<String>? alCambiar;
  final String? ayuda;

  /// null = crece con el texto.
  final int? lineas;
  final TextInputType? teclado;
  final bool oculto;
  final bool soloLectura;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Bloque(espacio: 6, [
      Text(tr(etiqueta), style: estilo(13, FontWeight.w600, C.gris)),
      TextField(
        controller: control,
        maxLines: lineas,
        keyboardType: teclado,
        obscureText: oculto,
        // Solo lectura: se ve apagado y con candado, y no se puede tocar.
        enabled: !soloLectura,
        onChanged: alCambiar,
        style: estilo(15, FontWeight.w600, soloLectura ? C.gris : C.texto),
        decoration: decoracionCampo(
          ayuda: ayuda,
          sufijo: soloLectura ? const Icon(Icons.lock_outline, size: 18, color: C.gris) : null,
        ).copyWith(fillColor: soloLectura ? C.campo.withValues(alpha: .5) : null),
      ),
    ]);
  }
}

class Selector extends StatelessWidget {
  const Selector(this.etiqueta, {super.key, required this.valor, required this.opciones, required this.alCambiar});
  final String etiqueta;
  final String valor;
  final List<String> opciones;
  final ValueChanged<String> alCambiar;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Bloque(espacio: 6, [
      Text(tr(etiqueta), style: estilo(13, FontWeight.w600, C.gris)),
      DropdownButtonFormField<String>(
        initialValue: valor,
        isExpanded: true,
        dropdownColor: C.campo,
        style: estilo(15, FontWeight.w600),
        decoration: decoracionCampo(),
        items: [
          for (final o in opciones)
            DropdownMenuItem(
              value: o,
              child: Text(tr(o), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) {
          if (v != null) alCambiar(v);
        },
      ),
    ]);
  }
}

/// Dos campos en la misma línea.
class Par extends StatelessWidget {
  const Par(this.izquierda, this.derecha, {super.key});
  final Widget izquierda;
  final Widget derecha;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Expanded(child: izquierda),
        Expanded(child: derecha),
      ],
    );
  }
}

class Interruptor extends StatelessWidget {
  const Interruptor(this.texto, {super.key, required this.valor, required this.alCambiar});
  final String texto;
  final bool valor;
  final ValueChanged<bool> alCambiar;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Row(
      children: [
        Expanded(child: Text(tr(texto), style: estilo(14, FontWeight.w600))),
        Switch(value: valor, onChanged: alCambiar),
      ],
    );
  }
}

/// Campo de contraseña con un botón para mostrarla u ocultarla.
class CampoClave extends StatefulWidget {
  const CampoClave(this.etiqueta, {super.key, required this.control, this.alEnviar});
  final String etiqueta;
  final TextEditingController control;
  final VoidCallback? alEnviar;

  @override
  State<CampoClave> createState() => _CampoClaveState();
}

class _CampoClaveState extends State<CampoClave> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Bloque(espacio: 6, [
      Text(tr(widget.etiqueta), style: estilo(13, FontWeight.w600, C.gris)),
      TextField(
        controller: widget.control,
        obscureText: !_visible,
        autocorrect: false,
        enableSuggestions: false,
        onSubmitted: widget.alEnviar == null ? null : (_) => widget.alEnviar!(),
        style: estilo(15, FontWeight.w600),
        decoration: decoracionCampo(
          sufijo: IconButton(
            tooltip: tr(_visible ? 'Ocultar contraseña' : 'Mostrar contraseña'),
            icon: Icon(_visible ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: C.gris),
            onPressed: () => setState(() => _visible = !_visible),
          ),
        ),
      ),
    ]);
  }
}

/// Campo grande para escribir un código de 6 caracteres (se ve en mayúsculas).
class CampoCodigo extends StatelessWidget {
  const CampoCodigo(this.etiqueta, {super.key, required this.control, this.alEnviar});
  final String etiqueta;
  final TextEditingController control;
  final VoidCallback? alEnviar;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Bloque(espacio: 6, [
      Text(tr(etiqueta), style: estilo(13, FontWeight.w600, C.gris)),
      TextField(
        controller: control,
        textAlign: TextAlign.center,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        enableSuggestions: false,
        maxLength: 9,
        onSubmitted: alEnviar == null ? null : (_) => alEnviar!(),
        inputFormatters: [_Mayusculas()],
        style: estilo(30, FontWeight.w700, C.naranja).copyWith(letterSpacing: 6),
        decoration: decoracionCampo(ayuda: 'ABC-DEF').copyWith(counterText: ''),
      ),
    ]);
  }
}

class _Mayusculas extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue anterior, TextEditingValue nuevo) =>
      nuevo.copyWith(text: nuevo.text.toUpperCase());
}

/// Ejecuta una acción de cuentas y muestra su error si falla. Devuelve true si salió bien.
/// Mientras espera al servidor tapa la pantalla, para que no se toque el botón dos veces.
Future<bool> intentar(BuildContext context, Future<void> Function() accion) async {
  final espera = OverlayEntry(
    builder: (_) => const ColoredBox(
      color: Color(0x99000000),
      child: Center(child: CircularProgressIndicator(color: C.naranja)),
    ),
  );
  FocusScope.of(context).unfocus();
  Overlay.of(context, rootOverlay: true).insert(espera);
  try {
    await accion();
    return context.mounted;
  } on ErrorCuenta catch (e) {
    if (context.mounted) aviso(context, e.mensaje);
    return false;
  } finally {
    espera
      ..remove()
      ..dispose();
  }
}

/// "En línea · Todo sincronizado" o los cambios que faltan por enviar.
class EstadoConexion extends StatelessWidget {
  const EstadoConexion({super.key, this.alTocar});
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final nube = almacen.nube;
    if (nube == null) return const SizedBox.shrink();
    final n = nube.cola.length;
    return Tarjeta(
      alTocar: alTocar,
      child: Row(
        spacing: 10,
        children: [
          nube.enLinea ? const Etiqueta('En línea', C.verde) : const Etiqueta('Sin conexión', C.rojo),
          Expanded(child: TextoGris(n == 0 ? 'Todo sincronizado' : tr('{n} cambios por enviar', {'n': n}))),
          if (alTocar != null) const Icon(Icons.chevron_right, color: C.gris),
        ],
      ),
    );
  }
}

/// "mar, 29 dic" en el idioma de la app.
String fechaHoy(BuildContext context) => MaterialLocalizations.of(context).formatMediumDate(DateTime.now());

/// Pregunta antes de una acción importante. Devuelve true si se confirma.
Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String mensaje,
  required String accion,
}) async {
  final si = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: C.tarjeta,
      title: Text(tr(titulo), style: estilo(18, FontWeight.w700)),
      content: Text(tr(mensaje), style: estilo(14, FontWeight.w500, C.gris)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(tr('Cancelar'), style: estilo(14, FontWeight.w700, C.texto)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(tr(accion), style: estilo(14, FontWeight.w700, C.rojo)),
        ),
      ],
    ),
  );
  return si ?? false;
}
