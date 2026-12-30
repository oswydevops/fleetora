// Dibujos hechos con código: el camión (quieto y animado) y la firma.
import 'dart:math' as math;

import 'dart:typed_data';
import 'dart:ui' show ImageByteFormat, PictureRecorder;

import 'package:material_ui/material_ui.dart';

import '../idiomas/idioma.dart';
import '../tema.dart';

Paint _relleno(Color c) => Paint()..color = c;
Paint _trazo(Color c, double ancho) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = ancho
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Path _poligono(List<Offset> puntos) => Path()..addPolygon(puntos, true);

/// El camión quieto (fichas de camión).
class DibujoCamion extends StatelessWidget {
  const DibujoCamion({super.key});

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Center(
      child: CustomPaint(size: const Size(300, 150), painter: _PintorCamion()),
    );
  }
}

/// El camión de la Bienvenida: entra rodando, levanta la volqueta y suelta la carga,
/// y se va por la derecha cuando se toca un botón. Tocarlo repite el volteo.
/// Si el teléfono tiene las animaciones desactivadas, se queda quieto.
class CamionAnimado extends StatefulWidget {
  const CamionAnimado({super.key});

  @override
  State<CamionAnimado> createState() => CamionAnimadoState();
}

class CamionAnimadoState extends State<CamionAnimado> with TickerProviderStateMixin {
  /// Posición: -1 fuera por la izquierda, 0 en su sitio, 1 fuera por la derecha.
  late final _posicion = AnimationController.unbounded(vsync: this, value: -1);

  /// Volteo completo: pausa, sube la volqueta, cae la carga, baja.
  late final _volteo = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));

  static final _subida = TweenSequence<double>([
    TweenSequenceItem(tween: ConstantTween(0), weight: 12),
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeOutBack)), weight: 28),
    TweenSequenceItem(tween: ConstantTween(1), weight: 25),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeInOutCubic)), weight: 35),
  ]);

  /// -1 fuera por la izquierda, 0 en su sitio, 1 fuera por la derecha (para los tests).
  @visibleForTesting
  double get posicion => _posicion.value;

  bool get _sinAnimaciones => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) entrar();
    });
  }

  @override
  void dispose() {
    _posicion.dispose();
    _volteo.dispose();
    super.dispose();
  }

  /// Entra desde la izquierda y, al frenar, voltea la carga.
  Future<void> entrar() async {
    _volteo.reset();
    if (_sinAnimaciones) {
      _posicion.value = 0;
      return;
    }
    _posicion.value = -1;
    await _posicion.animateTo(0, duration: const Duration(milliseconds: 1300), curve: Curves.easeOutCubic);
    if (mounted && _posicion.value == 0) _volteo.forward(from: 0);
  }

  /// Arranca y sale por la derecha (se espera antes de abrir la pantalla siguiente).
  Future<void> partir() async {
    if (_sinAnimaciones) return;
    _volteo.stop();
    _volteo.value = 0;
    await _posicion.animateTo(1, duration: const Duration(milliseconds: 600), curve: Curves.easeInCubic);
  }

  void _voltear() {
    if (_posicion.value == 0 && !_volteo.isAnimating && !_sinAnimaciones) _volteo.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return LayoutBuilder(
      builder: (context, medidas) {
        // Recorrido hasta quedar fuera de la pantalla por cada lado.
        final recorrido = medidas.maxWidth / 2 + 170;
        return Semantics(
          button: true,
          label: tr('Camión: tócalo para volcar la carga'),
          child: GestureDetector(
            onTap: _voltear,
            // Hueco arriba para que la volqueta levantada no tape el texto.
            child: Container(
              height: 172,
              padding: const EdgeInsets.only(top: 22),
              child: AnimatedBuilder(
                animation: Listenable.merge([_posicion, _volteo]),
                builder: (context, _) {
                  final distancia = _posicion.value * recorrido;
                  final t = _volteo.value;
                  final enMarcha = _posicion.isAnimating;
                  return Transform.translate(
                    offset: Offset(distancia, 0),
                    child: Center(
                      child: CustomPaint(
                        size: const Size(300, 150),
                        painter: _PintorCamion(
                          giroRuedas: distancia / 17,
                          volqueta: _subida.transform(t),
                          carga: ((t - 0.3) / 0.45).clamp(0.0, 1.0),
                          // Traqueteo de la carrocería mientras rueda.
                          rebote: enMarcha ? math.sin(distancia / 9) * 1.4 : 0,
                          humo: enMarcha,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PintorCamion extends CustomPainter {
  _PintorCamion({this.giroRuedas = 0, this.volqueta = 0, this.carga = 0, this.rebote = 0, this.humo = false});

  /// Ángulo de las ruedas en radianes.
  final double giroRuedas;

  /// 0 = volqueta bajada, 1 = levantada del todo.
  final double volqueta;

  /// Avance de la carga que cae (0..1).
  final double carga;

  /// Desplazamiento vertical de la carrocería (traqueteo).
  final double rebote;

  /// Humo del escape mientras rueda.
  final bool humo;

  static const _bisagra = Offset(24, 104);
  static const _anguloMax = 0.5;

  /// Un punto de la volqueta después de girarla sobre la bisagra trasera.
  Offset _girado(Offset p, double angulo) {
    final d = p - _bisagra;
    final c = math.cos(-angulo), s = math.sin(-angulo);
    return _bisagra + Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final angulo = volqueta * _anguloMax;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(150, 132), width: 280, height: 18),
      _relleno(const Color(0x80000000)),
    );

    if (humo) {
      for (var i = 0; i < 3; i++) {
        canvas.drawCircle(
          Offset(4 - i * 11.0, 110 - i * 5.0 + rebote),
          5 + i * 2.5,
          _relleno(Color.fromRGBO(160, 160, 170, 0.35 - i * 0.1)),
        );
      }
    }

    canvas.save();
    canvas.translate(0, rebote);

    // Pistón hidráulico (solo se ve con la volqueta levantada).
    if (angulo > 0.01) {
      canvas.drawLine(
        const Offset(132, 106),
        _girado(const Offset(120, 102), angulo),
        _trazo(const Color(0xFF8A8A92), 6),
      );
    }

    // La volqueta, girada sobre su bisagra trasera.
    canvas.save();
    canvas.translate(_bisagra.dx, _bisagra.dy);
    canvas.rotate(-angulo);
    canvas.translate(-_bisagra.dx, -_bisagra.dy);
    canvas.drawPath(
      _poligono(const [Offset(18, 42), Offset(186, 42), Offset(176, 104), Offset(30, 104)]),
      _relleno(C.naranja),
    );
    for (final x in [45.0, 78.0, 111.0, 144.0]) {
      canvas.drawLine(Offset(x, 48), Offset(x, 98), _trazo(const Color(0xFFC9471A), 5));
    }
    canvas.restore();

    // Chasis y cabina.
    canvas.drawRect(const Rect.fromLTWH(14, 106, 262, 12), _relleno(const Color(0xFF4A4A52)));
    canvas.drawPath(
      _poligono(const [Offset(196, 52), Offset(242, 52), Offset(274, 84), Offset(274, 106), Offset(196, 106)]),
      _relleno(const Color(0xFFDADADF)),
    );
    canvas.drawPath(
      _poligono(const [Offset(208, 62), Offset(238, 62), Offset(260, 84), Offset(208, 84)]),
      _relleno(const Color(0xFF2A3340)),
    );
    canvas.restore();

    // La carga cae por detrás: piedras con algo de gravedad.
    if (carga > 0 && carga < 1) {
      final salida = _girado(const Offset(20, 60), angulo) + Offset(0, rebote);
      for (var i = 0; i < 9; i++) {
        final t = ((carga - i * 0.06) / 0.55).clamp(0.0, 1.0);
        if (t == 0 || t == 1) continue;
        final p = salida + Offset(-6 - t * (18 + i * 2.0), t * t * (128 - salida.dy));
        canvas.drawCircle(p, 3.5 + (i % 3), _relleno(i.isEven ? const Color(0xFFB5651D) : const Color(0xFF8C8C94)));
      }
      // Polvareda al tocar el suelo.
      final polvo = ((carga - 0.35) / 0.65).clamp(0.0, 1.0);
      if (polvo > 0) {
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(4, 126), width: 20 + polvo * 40, height: 8 + polvo * 10),
          _relleno(Color.fromRGBO(181, 101, 29, 0.35 * (1 - polvo))),
        );
      }
    }

    // Ruedas con radios para que se vea que giran.
    for (final x in [54.0, 94.0, 244.0]) {
      final centro = Offset(x, 118);
      canvas.drawCircle(centro, 17, _relleno(const Color(0xFF0B0B0D)));
      canvas.drawCircle(centro, 17, _trazo(const Color(0xFF6A6A72), 3));
      for (var k = 0; k < 3; k++) {
        final a = giroRuedas + k * 2 * math.pi / 3;
        canvas.drawLine(centro, centro + Offset(math.cos(a), math.sin(a)) * 12, _trazo(const Color(0xFF6A6A72), 2.5));
      }
      canvas.drawCircle(centro, 6, _relleno(const Color(0xFF9A9AA2)));
    }
  }

  @override
  bool shouldRepaint(_PintorCamion old) =>
      old.giroRuedas != giroRuedas ||
      old.volqueta != volqueta ||
      old.carga != carga ||
      old.rebote != rebote ||
      old.humo != humo;
}

/// Zona donde el receptor firma con el dedo.
class PanelFirma extends StatefulWidget {
  const PanelFirma({super.key});

  @override
  State<PanelFirma> createState() => PanelFirmaState();
}

class PanelFirmaState extends State<PanelFirma> {
  final List<Offset?> _puntos = [];

  /// La firma como imagen PNG, o null si no se ha firmado.
  Future<Uint8List?> imagen() async {
    if (_puntos.isEmpty) return null;
    final medidas = context.size!;
    final grabadora = PictureRecorder();
    final lienzo = Canvas(grabadora)
      ..scale(2)
      ..drawRect(Offset.zero & medidas, Paint()..color = C.tarjeta);
    _PintorFirma(_puntos).paint(lienzo, medidas);
    final dibujo = await grabadora.endRecording().toImage((medidas.width * 2).round(), (medidas.height * 2).round());
    return (await dibujo.toByteData(format: ImageByteFormat.png))?.buffer.asUint8List();
  }

  void _agregar(Offset p) => setState(() => _puntos.add(p));

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Container(
      height: 120,
      decoration: BoxDecoration(
        color: C.tarjeta,
        border: Border.all(color: C.borde),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (_puntos.isEmpty) Center(child: Text(tr('Firmar aquí'), style: estilo(14, FontWeight.w500, C.gris))),
          // Los detectores de arrastre vertical y horizontal ganan al
          // desplazamiento de la pantalla mientras se firma.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: (d) => _agregar(d.localPosition),
              onVerticalDragUpdate: (d) => _agregar(d.localPosition),
              onVerticalDragEnd: (_) => _puntos.add(null),
              onHorizontalDragStart: (d) => _agregar(d.localPosition),
              onHorizontalDragUpdate: (d) => _agregar(d.localPosition),
              onHorizontalDragEnd: (_) => _puntos.add(null),
              child: CustomPaint(painter: _PintorFirma(List.of(_puntos))),
            ),
          ),
          if (_puntos.isNotEmpty)
            Positioned(
              right: 4,
              top: 4,
              child: IconButton(
                onPressed: () => setState(_puntos.clear),
                tooltip: tr('Borrar firma'),
                icon: const Icon(Icons.close, size: 18),
              ),
            ),
        ],
      ),
    );
  }
}

class _PintorFirma extends CustomPainter {
  _PintorFirma(this.puntos);
  final List<Offset?> puntos;

  @override
  void paint(Canvas canvas, Size size) {
    final lapiz = _trazo(C.texto, 2.5);
    for (var i = 0; i < puntos.length - 1; i++) {
      final a = puntos[i], b = puntos[i + 1];
      if (a != null && b != null) canvas.drawLine(a, b, lapiz);
    }
  }

  @override
  bool shouldRepaint(_PintorFirma old) => old.puntos.length != puntos.length;
}
