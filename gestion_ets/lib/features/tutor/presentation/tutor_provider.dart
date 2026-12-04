import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../../../core/error/failures.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../domain/tutor.dart';

/// Reloj del tutor (se cambia en las pruebas para el límite diario).
final Provider<DateTime Function()> relojTutorProvider =
    Provider<DateTime Function()>((Ref ref) => DateTime.now);

/// Guía oficial de un examen (por su enlace), o `null` si aún no está.
final AutoDisposeFutureProviderFamily<GuiaOficial?, String> guiaOficialProvider =
    FutureProvider.autoDispose.family<GuiaOficial?, String>(
  (Ref ref, String url) => ref.watch(guiasRepositoryProvider).guia(url),
);

/// Materia y enlace de su guía.
typedef ExamenTutor = ({String materia, String guiaUrl});

/// Estado de una conversación con el tutor.
class EstadoTutor {
  const EstadoTutor({
    this.mensajes = const <MensajeTutor>[],
    this.enviando = false,
    this.error,
  });

  final List<MensajeTutor> mensajes;
  final bool enviando;

  /// Último error (se borra al volver a preguntar).
  final String? error;
}

/// Conversación con el tutor de una materia. Vive mientras la pantalla está
/// abierta (no se guarda).
final AutoDisposeNotifierProviderFamily<TutorChat, EstadoTutor, ExamenTutor>
    tutorChatProvider =
    NotifierProvider.autoDispose.family<TutorChat, EstadoTutor, ExamenTutor>(
  TutorChat.new,
);

class TutorChat extends AutoDisposeFamilyNotifier<EstadoTutor, ExamenTutor> {
  @override
  EstadoTutor build(ExamenTutor arg) => const EstadoTutor();

  /// Preguntas que le quedan hoy a la cuenta activa (0 sin sesión).
  int restantes() {
    final String? cuenta = ref.read(idCuentaActivaProvider);
    if (cuenta == null) return 0;
    return ref
        .read(usoTutorStoreProvider)
        .uso(cuenta)
        .restantes(ref.read(relojTutorProvider)());
  }

  /// Envía una pregunta. Devuelve `false` si no se pudo (el error queda en
  /// el estado y la pregunta no se cuenta).
  Future<bool> preguntar(String pregunta) async {
    final String texto = pregunta.trim();
    final String? cuenta = ref.read(idCuentaActivaProvider);
    if (texto.isEmpty || state.enviando) return false;
    if (cuenta == null) {
      state = EstadoTutor(
          mensajes: state.mensajes, error: 'Inicia sesión para usar el tutor.');
      return false;
    }
    if (restantes() <= 0) {
      state = EstadoTutor(
        mensajes: state.mensajes,
        error: 'Ya usaste tus $limitePreguntasDiarias preguntas de hoy. '
            'Vuelve mañana.',
      );
      return false;
    }

    final List<MensajeTutor> anteriores = state.mensajes;
    final List<MensajeTutor> conPregunta = <MensajeTutor>[
      ...anteriores,
      MensajeTutor(RolMensaje.alumno, texto),
    ];
    state = EstadoTutor(mensajes: conPregunta, enviando: true);

    try {
      final GuiaOficial? guia =
          await ref.read(guiaOficialProvider(arg.guiaUrl).future);
      if (guia == null || !guia.sirve) {
        throw const NotFoundFailure(
            'La guía de esta materia no se puede leer automáticamente.');
      }
      final String respuesta = await ref.read(clienteIaProvider).responder(
            mensajesParaApi(
              sistema: promptSistema(materia: arg.materia, guia: guia.texto),
              conversacion: conPregunta,
            ),
          );
      final UsoTutorStore store = ref.read(usoTutorStoreProvider);
      await store.guardar(
        cuenta,
        store.uso(cuenta).conUnaMas(ref.read(relojTutorProvider)()),
      );
      state = EstadoTutor(mensajes: <MensajeTutor>[
        ...conPregunta,
        MensajeTutor(RolMensaje.tutor, respuesta),
      ]);
      return true;
    } on Failure catch (f) {
      // La pregunta se quita para que el alumno la pueda reenviar.
      state = EstadoTutor(mensajes: anteriores, error: f.message);
      return false;
    }
  }
}
