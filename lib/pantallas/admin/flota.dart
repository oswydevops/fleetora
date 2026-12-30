// Pantallas: Camiones (lista, formulario, ficha) y Choferes (lista, formulario, ficha).

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../datos/paises.dart';
import '../../tema.dart';
import '../../widgets/barras.dart';
import '../../widgets/comunes.dart';
import '../../widgets/dibujos.dart';
import 'invitacion.dart';

const _sinAsignar = 'Sin asignar';

String _subtituloFlota() => tr('{camiones} camiones · {choferes} choferes', {
  'camiones': almacen.totalCamiones,
  'choferes': almacen.choferesActivos,
});

Widget _pestanas(BuildContext context, String actual) {
  return Pastillas(
    const ['Camiones', 'Choferes'],
    elegida: actual,
    alElegir: (p) {
      if (p != actual) irA(context, p == 'Camiones' ? const AdCamiones() : const AdChoferes());
    },
  );
}

Widget _historial(Iterable<Viaje> viajes) {
  if (viajes.isEmpty) return const TextoGris('Todavía no tiene viajes.');
  return Tarjeta(
    child: Bloque(espacio: 12, [
      for (final v in viajes)
        Fila(titulo: '${v.codigo} · ${v.salida}', detalle: v.ruta, fin: Etiqueta(v.estado.nombre, v.estado.color)),
    ]),
  );
}

// ================= CAMIONES =================
class AdCamiones extends StatefulWidget {
  const AdCamiones({super.key});

  @override
  State<AdCamiones> createState() => _AdCamionesState();
}

class _AdCamionesState extends State<AdCamiones> {
  String _filtro = 'Todos';

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Flota',
      subtitulo: _subtituloFlota(),
      barra: const BarraAdmin(3),
      contenido: (context) => [
        _pestanas(context, 'Camiones'),
        Pastillas(
          ['Todos', for (final e in EstadoCamion.values) e.nombre],
          elegida: _filtro,
          alElegir: (f) => setState(() => _filtro = f),
        ),
        for (final c in almacen.camiones.where((c) => _filtro == 'Todos' || c.estado.nombre == _filtro))
          Tarjeta(
            alTocar: () => abrir(context, AdCamionDetalle(c)),
            child: Bloque(espacio: 4, [
              Row(
                children: [
                  Expanded(child: Text(c.matricula, style: estilo(16, FontWeight.w700))),
                  Etiqueta(c.estado.nombre, c.estado.color),
                ],
              ),
              Text('${c.marca} ${c.modelo} · ${c.anio} · ${tr(c.tipo)}', style: estilo(13)),
              TextoGris('${numero(c.capacidad)} ${c.unidad} · ${numero(c.kilometraje)} km'),
              TextoGris(
                c.choferHabitual == null
                    ? 'Sin chofer habitual'
                    : tr('Chofer habitual: {nombre}', {'nombre': c.choferHabitual}),
              ),
            ]),
          ),
        BotonPrincipal('Agregar camión', () => abrir(context, const AdCamionForm()), icono: Icons.add),
      ],
    );
  }
}

class AdCamionForm extends StatefulWidget {
  const AdCamionForm({super.key, this.camion});

  /// null = camión nuevo; si no, se edita el recibido.
  final Camion? camion;

  @override
  State<AdCamionForm> createState() => _AdCamionFormState();
}

class _AdCamionFormState extends State<AdCamionForm> {
  late final Camion? c = widget.camion;
  late final _matricula = TextEditingController(text: c?.matricula);
  late final _marca = TextEditingController(text: c?.marca);
  late final _modelo = TextEditingController(text: c?.modelo);
  late final _anio = TextEditingController(text: c?.anio.toString());
  late final _capacidad = TextEditingController(text: c == null ? '' : numero(c!.capacidad));
  late final _km = TextEditingController(text: c?.kilometraje.toString() ?? '0');
  late String _tipo = c?.tipo ?? 'Rígido';
  late String _unidad = c?.unidad ?? 't';
  late EstadoCamion _estado = c?.estado ?? EstadoCamion.disponible;
  late String _chofer = c?.choferHabitual ?? _sinAsignar;

  @override
  void dispose() {
    for (final t in [_matricula, _marca, _modelo, _anio, _capacidad, _km]) {
      t.dispose();
    }
    super.dispose();
  }

  void _guardar() {
    final matricula = _matricula.text.trim().toUpperCase();
    final anio = int.tryParse(_anio.text);
    final capacidad = double.tryParse(_capacidad.text.replaceAll(' ', '').replaceAll(',', '.'));
    final km = int.tryParse(_km.text);
    if (matricula.isEmpty || anio == null || capacidad == null || km == null) {
      aviso(context, 'Completa matrícula, año, capacidad y kilometraje');
      return;
    }
    if (almacen.camiones.any((x) => x != c && x.matricula == matricula)) {
      aviso(context, 'Ya existe un camión con esa matrícula');
      return;
    }
    if (matricula.length > 20) return aviso(context, 'La matrícula es demasiado larga');
    if (capacidad < 0 || km < 0) return aviso(context, 'La capacidad y el kilometraje no pueden ser negativos');
    final antes = c?.matricula;
    final destino =
        (c ?? Camion(matricula: '', marca: '', modelo: '', anio: 0, tipo: '', capacidad: 0, estado: _estado))
          ..matricula = matricula
          ..marca = _marca.text.trim()
          ..modelo = _modelo.text.trim()
          ..anio = anio
          ..tipo = _tipo
          ..capacidad = capacidad
          ..unidad = _unidad
          ..kilometraje = km;
    almacen
      ..guardarCamion(destino, habitual: almacen.choferes.where((x) => x.completo == _chofer).firstOrNull, antes: antes)
      ..cambiarEstadoCamion(destino, _estado);
    volver(context);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final tipos = {'Rígido', 'Tractocamión', 'Cisterna', 'Otro', _tipo}.toList();
    final choferes = {_sinAsignar, for (final x in almacen.choferes) x.completo, _chofer}.toList();
    return Pantalla(
      titulo: c == null ? 'Agregar camión' : 'Editar camión',
      subtitulo: 'Matrícula única por empresa',
      atras: true,
      contenido: (context) => [
        Campo('Matrícula', control: _matricula, ayuda: 'TRK-000'),
        Par(Campo('Marca', control: _marca), Campo('Modelo', control: _modelo)),
        Par(
          Campo('Año', control: _anio, teclado: TextInputType.number),
          Selector('Tipo', valor: _tipo, opciones: tipos, alCambiar: (v) => setState(() => _tipo = v)),
        ),
        Par(
          Campo('Capacidad de carga', control: _capacidad, ayuda: '8', teclado: TextInputType.number),
          Selector(
            'Unidad',
            valor: _unidad,
            opciones: const ['t', 'kg', 'lb'],
            alCambiar: (v) => setState(() => _unidad = v),
          ),
        ),
        Selector(
          'Estado',
          valor: _estado.nombre,
          opciones: [
            // "En viaje" lo ponen los propios viajes.
            for (final e in EstadoCamion.values)
              if (e != EstadoCamion.enViaje || _estado == e) e.nombre,
          ],
          alCambiar: (v) => setState(() => _estado = EstadoCamion.values.firstWhere((e) => e.nombre == v)),
        ),
        Campo('Kilometraje', control: _km, teclado: TextInputType.number),
        Selector(
          'Chofer habitual (opcional)',
          valor: _chofer,
          opciones: choferes,
          alCambiar: (v) => setState(() => _chofer = v),
        ),
        BotonPrincipal('Guardar camión', _guardar),
        BotonSecundario('Cancelar', () => volver(context)),
      ],
    );
  }
}

class AdCamionDetalle extends StatelessWidget {
  const AdCamionDetalle(this.camion, {super.key});
  final Camion camion;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: camion.matricula,
      subtitulo: '${camion.marca} ${camion.modelo} · ${camion.anio}',
      atras: true,
      accion: BotonRedondo(Icons.edit_outlined, () => abrir(context, AdCamionForm(camion: camion)), etiqueta: 'Editar'),
      barra: const BarraAdmin(3),
      contenido: (context) => [
        const DibujoCamion(),
        Center(child: Etiqueta(camion.estado.nombre, camion.estado.color)),
        TablaDatos({
          'Tipo': camion.tipo,
          'Capacidad': '${numero(camion.capacidad)} ${camion.unidad}',
          'Kilometraje': '${numero(camion.kilometraje)} km',
          'Chofer habitual': camion.choferHabitual ?? _sinAsignar,
        }),
        const Seccion('Cambiar estado'),
        Pastillas(
          [for (final e in EstadoCamion.values) e.nombre],
          enVarias: true,
          elegida: camion.estado.nombre,
          alElegir: (n) {
            final nuevo = EstadoCamion.values.firstWhere((e) => e.nombre == n);
            if (nuevo == camion.estado) return;
            if (nuevo == EstadoCamion.enViaje || camion.estado == EstadoCamion.enViaje) {
              return aviso(context, '«En viaje» se pone y se quita solo, al iniciar y terminar los viajes');
            }
            almacen.cambiarEstadoCamion(camion, nuevo);
          },
        ),
        const Seccion('Historial de viajes'),
        _historial(almacen.viajes.where((v) => v.camion == camion.matricula)),
      ],
    );
  }
}

// ================= CHOFERES =================
class AdChoferes extends StatefulWidget {
  const AdChoferes({super.key});

  @override
  State<AdChoferes> createState() => _AdChoferesState();
}

class _AdChoferesState extends State<AdChoferes> {
  String _filtro = 'Todos';

  static const _filtros = {
    'Todos': null,
    'Activos': EstadoCuenta.activa,
    'Pendientes': EstadoCuenta.pendiente,
    'Inactivos': EstadoCuenta.inactiva,
  };

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Flota',
      subtitulo: _subtituloFlota(),
      barra: const BarraAdmin(3),
      contenido: (context) => [
        _pestanas(context, 'Choferes'),
        Pastillas(_filtros.keys.toList(), elegida: _filtro, alElegir: (f) => setState(() => _filtro = f)),
        for (final c in almacen.choferes.where((c) => _filtros[_filtro] == null || c.estado == _filtros[_filtro]))
          Tarjeta(
            alTocar: () => abrir(context, AdChoferDetalle(c)),
            child: Fila(
              inicial: iniciales(c.completo),
              foto: c.foto,
              titulo: c.completo,
              detalle:
                  '${c.camionHabitual == null ? tr('Sin camión habitual') : tr('Camión habitual {camion}', {'camion': c.camionHabitual})}\n'
                  '${tr('Licencia {cat} · vence {fecha}', {'cat': c.categoria, 'fecha': c.vencimiento})}',
              fin: EtiquetaEstado(c.estado),
            ),
          ),
        if (almacen.choferes.isEmpty)
          const TextoGris('Todavía no hay choferes. Crea el primero y compártele su código de activación.'),
        BotonPrincipal('Crear chofer', () => abrir(context, const AdChoferForm()), icono: Icons.add),
      ],
    );
  }
}

/// Activo (verde), Inactivo (gris) o Pendiente de activar (ámbar).
class EtiquetaEstado extends StatelessWidget {
  const EtiquetaEstado(this.estado, {super.key});
  final EstadoCuenta estado;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Etiqueta(estado.nombre, switch (estado) {
      EstadoCuenta.activa => C.verde,
      EstadoCuenta.pendiente => C.ambar,
      EstadoCuenta.inactiva => C.plata,
    });
  }
}

class AdChoferForm extends StatefulWidget {
  const AdChoferForm({super.key, this.chofer});
  final Chofer? chofer;

  @override
  State<AdChoferForm> createState() => _AdChoferFormState();
}

class _AdChoferFormState extends State<AdChoferForm> {
  late final Chofer? c = widget.chofer;
  late final _nombre = TextEditingController(text: c?.nombre);
  late final _apellidos = TextEditingController(text: c?.apellidos);
  late final _telefono = TextEditingController(text: _telefonoInicial);
  late final _correo = TextEditingController(text: c?.correo);
  late final _licencia = TextEditingController(text: c?.licencia);
  late final _vence = TextEditingController(text: c?.vencimiento);
  late String _categoria = c?.categoria ?? 'C';
  late String _camion = c?.camionHabitual ?? _sinAsignar;

  /// El chofer trabaja desde la sede de la empresa: de ahí salen el prefijo del teléfono y su país.
  /// La foto, el documento de identidad y el domicilio los pone él mismo al activar su cuenta.
  final _pais = pais(almacen.admin.sede.pais);
  late final _telefonoInicial = (c?.telefono.isNotEmpty ?? false) ? c!.telefono : '${_pais.prefijo} ';

  @override
  void dispose() {
    for (final t in [_nombre, _apellidos, _telefono, _correo, _licencia, _vence]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_nombre.text.trim().isEmpty || _apellidos.text.trim().isEmpty) {
      return aviso(context, 'Completa nombre y apellidos');
    }
    final telefono = telefonoOVacio(_telefono.text, prefijo: _pais.prefijo);
    final correo = correoOVacio(_correo.text);
    final error = validarContacto(telefono: telefono, correo: correo);
    if (error != null) return aviso(context, error);
    final vence = _vence.text.trim();
    if (vence.isNotEmpty && leerFecha(vence) == null) {
      return aviso(context, 'Escribe la fecha de vencimiento como dd/mm/aaaa');
    }

    // La cuenta (teléfono o correo únicos en todo el sistema) primero; si falla, no se guarda nada.
    final existente = c;
    late final String usuarioId;
    final nombre = _nombre.text.trim(), apellidos = _apellidos.text.trim();
    final ok = await intentar(context, () async {
      if (existente?.usuarioId != null) {
        usuarioId = existente!.usuarioId!;
        await cuentas.actualizarContacto(
          usuarioId,
          nombre: nombre,
          apellidos: apellidos,
          telefono: telefono,
          correo: correo,
        );
      } else {
        final u = await cuentas.crearChofer(nombre: nombre, apellidos: apellidos, telefono: telefono, correo: correo);
        usuarioId = u.id;
      }
    });
    if (!ok) return;
    almacen.guardarChofer(
      (existente ?? Chofer(nombre: '', apellidos: ''))
        ..usuarioId = usuarioId
        ..nombre = nombre
        ..apellidos = apellidos
        ..licencia = _licencia.text.trim()
        ..vencimiento = vence
        ..categoria = _categoria
        ..camionHabitual = _camion == _sinAsignar ? null : _camion,
    );
    if (!mounted) return;

    if (existente == null) {
      // Todo chofer nuevo nace pendiente de activar: se le comparte su código.
      late CodigoAcceso codigo;
      final conCodigo = await intentar(context, () async => codigo = await cuentas.generarCodigoActivacion(usuarioId));
      if (!mounted) return;
      // Sin código (se cortó la conexión) el chofer ya está creado: se reenvía desde su ficha.
      if (!conCodigo) return volver(context);
      unawaited(
        Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => PantallaCompartirCodigo(codigo))),
      );
    } else {
      volver(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final camiones = {_sinAsignar, for (final x in almacen.camiones) x.matricula, _camion}.toList();
    return Pantalla(
      titulo: c == null ? 'Crear chofer' : 'Editar chofer',
      subtitulo: 'Se crea una cuenta con rol Chofer',
      atras: true,
      contenido: (context) => [
        Par(Campo('Nombre', control: _nombre), Campo('Apellidos', control: _apellidos)),
        const TextoGris('Teléfono y/o correo: al menos uno. Con él iniciará sesión.'),
        Campo('Teléfono', control: _telefono, teclado: TextInputType.phone),
        Campo('Correo', control: _correo, teclado: TextInputType.emailAddress),
        Campo('Número de licencia', control: _licencia),
        Par(
          Selector(
            'Categoría',
            valor: _categoria,
            opciones: const ['B', 'C', 'D', 'E'],
            alCambiar: (v) => setState(() => _categoria = v),
          ),
          Campo('Vencimiento', control: _vence, ayuda: 'dd/mm/aaaa'),
        ),
        Selector(
          'Camión habitual (opcional)',
          valor: _camion,
          opciones: camiones,
          alCambiar: (v) => setState(() => _camion = v),
        ),
        if (c == null)
          const TextoGris(
            'Recibirá un código de activación para crear su contraseña. Su foto, su documento de identidad '
            'y su domicilio los añade él mismo al activar la cuenta.',
          ),
        BotonPrincipal('Guardar chofer', _guardar),
        BotonSecundario('Cancelar', () => volver(context)),
      ],
    );
  }
}

class AdChoferDetalle extends StatefulWidget {
  const AdChoferDetalle(this.chofer, {super.key});
  final Chofer chofer;

  @override
  State<AdChoferDetalle> createState() => _AdChoferDetalleState();
}

class _AdChoferDetalleState extends State<AdChoferDetalle> {
  Chofer get chofer => widget.chofer;

  /// Detalle de la tarjeta "Pendiente de activar": su código o que ya venció.
  String _codigo = 'Cargando…';

  @override
  void initState() {
    super.initState();
    if (chofer.pendiente) unawaited(_leerCodigo());
  }

  Future<void> _leerCodigo() async {
    String texto;
    try {
      final c = await cuentas.codigoActivacionVigente(chofer.usuarioId!);
      texto = c == null
          ? 'Su código venció o se anuló. Reenvíale uno nuevo.'
          : tr('Código {codigo} · vence el {fecha}', {'codigo': c.visible, 'fecha': fechaCorta(c.venceEn)});
    } on ErrorCuenta catch (e) {
      texto = e.mensaje;
    }
    if (mounted) setState(() => _codigo = texto);
  }

  Future<void> _compartir(Future<CodigoAcceso> Function(String usuarioId) generar) async {
    late CodigoAcceso codigo;
    if (!await intentar(context, () async => codigo = await generar(chofer.usuarioId!)) || !mounted) return;
    abrir(context, PantallaCompartirCodigo(codigo));
    if (chofer.pendiente) unawaited(_leerCodigo());
  }

  Future<void> _desactivar(BuildContext context) async {
    final si = await confirmar(
      context,
      titulo: 'Desactivar cuenta',
      mensaje: 'No podrá entrar a la app. Su historial de viajes se conserva y puedes reactivarla cuando quieras.',
      accion: 'Desactivar',
    );
    if (si && context.mounted) await intentar(context, () => cuentas.desactivar(chofer.usuarioId!));
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: chofer.completo,
      subtitulo: '${tr('Chofer')} · ${tr(chofer.estado.nombre)}',
      atras: true,
      accion: BotonRedondo(Icons.edit_outlined, () => abrir(context, AdChoferForm(chofer: chofer)), etiqueta: 'Editar'),
      barra: const BarraAdmin(3),
      contenido: (context) => [
        Tarjeta(
          child: Fila(
            inicial: iniciales(chofer.completo),
            foto: chofer.foto,
            titulo: chofer.completo,
            detalle: cuentas.empresaActual?.nombre ?? '',
            fin: EtiquetaEstado(chofer.estado),
          ),
        ),
        if (chofer.pendiente)
          Tarjeta(
            borde: C.ambar,
            child: Fila(icono: Icons.hourglass_empty, color: C.ambar, titulo: 'Pendiente de activar', detalle: _codigo),
          ),
        Par(
          BotonSecundario(
            'Llamar',
            () => aviso(context, tr('Llamada simulada a {tel}', {'tel': chofer.telefono})),
            icono: Icons.call_outlined,
          ),
          BotonSecundario(
            'Correo',
            () => aviso(context, tr('Correo simulado a {correo}', {'correo': chofer.correo})),
            icono: Icons.mail_outline,
          ),
        ),
        TablaDatos({
          'Teléfono': chofer.telefono.isEmpty ? '—' : chofer.telefono,
          'Correo': chofer.correo.isEmpty ? '—' : chofer.correo,
          pais(chofer.sede.pais).documento.etiqueta: chofer.documento.isEmpty ? '—' : chofer.documento,
          'Domicilio': chofer.domicilioResumen.isEmpty ? '—' : chofer.domicilioResumen,
          'Licencia': tr('{licencia} · categoría {cat}', {
            'licencia': chofer.licencia.isEmpty ? '—' : chofer.licencia,
            'cat': chofer.categoria,
          }),
          'Vencimiento': chofer.vencimiento.isEmpty ? '—' : chofer.vencimiento,
          'Camión habitual': chofer.camionHabitual ?? _sinAsignar,
        }),
        Tarjeta(
          child: Fila(
            icono: Icons.schedule,
            titulo: 'Disponibilidad',
            detalle: switch (chofer.estado) {
              EstadoCuenta.inactiva => 'Cuenta desactivada',
              EstadoCuenta.pendiente => 'Pendiente de activar',
              EstadoCuenta.activa => almacen.choferOcupado(chofer.completo) ? 'En viaje' : 'Libre',
            },
          ),
        ),
        const Seccion('Viajes asignados e historial'),
        _historial(almacen.viajes.where((v) => v.chofer == chofer.completo)),
        if (chofer.usuarioId != null) ...[
          const Seccion('Cuenta'),
          ...switch (chofer.estado) {
            EstadoCuenta.pendiente => [
              BotonPrincipal(
                'Reenviar código',
                () => _compartir(cuentas.generarCodigoActivacion),
                icono: Icons.send_outlined,
              ),
              const TextoGris('Se genera un código nuevo y el anterior deja de valer.'),
            ],
            EstadoCuenta.activa => [
              BotonSecundario(
                'Generar código de restablecimiento',
                () => _compartir(cuentas.generarCodigoRestablecimiento),
                icono: Icons.lock_reset,
              ),
              const TextoGris('Para cuando olvide su contraseña. Vale 24 horas y una sola vez.'),
              BotonSecundario('Desactivar cuenta', () => _desactivar(context), icono: Icons.block, color: C.rojo),
            ],
            EstadoCuenta.inactiva => [
              BotonPrincipal(
                'Reactivar',
                () => intentar(context, () => cuentas.reactivar(chofer.usuarioId!)),
                icono: Icons.check_circle_outline,
              ),
              const TextoGris('No puede entrar a la app. Su historial se conserva.'),
            ],
          },
        ],
      ],
    );
  }
}
