// Notificaciones push (Firebase, solo Android). Si el teléfono no tiene los servicios de Google
// o la app se compiló sin google-services.json, la app funciona igual: los avisos se ven en su lista.
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

abstract class Push {
  /// Registra este teléfono en Firebase y devuelve su identificador.
  Future<String> registrar();

  /// Firebase cambió el identificador: hay que decírselo al servidor.
  Stream<void> get renovado;

  /// Llegó un aviso con la app abierta.
  Stream<void> get recibido;

  /// Pregunta si se pueden mostrar notificaciones (Android 13 o superior). true = se puede.
  Future<bool> pedirPermiso();

  /// Este teléfono deja de recibir.
  Future<void> olvidar();
}

class PushFirebase implements Push {
  PushFirebase._();

  static Future<PushFirebase?> conectar() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      await Firebase.initializeApp();
      return PushFirebase._();
    } catch (e) {
      debugPrint('Sin push: $e');
      return null;
    }
  }

  FirebaseMessaging get _m => FirebaseMessaging.instance;

  /// Mientras se pide, el identificador lo recoge [registrar] y no cuenta como cambio.
  bool _pidiendo = false;
  String? _ultimo;

  @override
  Future<String> registrar() async {
    _pidiendo = true;
    try {
      final (id, _) = await (_m.onRegistered.first, _m.register()).wait.timeout(const Duration(seconds: 30));
      return _ultimo = id;
    } on ParallelWaitError catch (e) {
      throw Exception('$e');
    } finally {
      _pidiendo = false;
    }
  }

  @override
  Stream<void> get renovado => _m.onRegistered.where((id) => !_pidiendo && id != _ultimo);

  @override
  Stream<void> get recibido => FirebaseMessaging.onMessage;

  @override
  Future<bool> pedirPermiso() async =>
      (await _m.requestPermission()).authorizationStatus == AuthorizationStatus.authorized;

  @override
  Future<void> olvidar() => _m.unregister().timeout(const Duration(seconds: 15));

  /// Llama a [f] con el id del aviso cuando se toca una notificación, también si abrió la app.
  Future<void> alTocar(void Function(String aviso) f) async {
    void abrir(RemoteMessage? m) {
      if (m?.data['aviso'] case final String id) f(id);
    }

    FirebaseMessaging.onMessageOpenedApp.listen(abrir);
    abrir(await _m.getInitialMessage());
  }
}
