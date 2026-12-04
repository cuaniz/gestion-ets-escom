import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../../../core/widgets/loading_view.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../domain/tutor.dart';
import 'tutor_provider.dart';

/// **Tutor con IA (F3.4).** Chat que responde dudas y genera ejercicios
/// usando solo la guía oficial del examen.
class TutorScreen extends ConsumerStatefulWidget {
  const TutorScreen({super.key, required this.materia, required this.guiaUrl});

  final String materia;
  final String guiaUrl;

  @override
  ConsumerState<TutorScreen> createState() => _TutorScreenState();
}

class _TutorScreenState extends ConsumerState<TutorScreen> {
  final TextEditingController _pregunta = TextEditingController();
  final ScrollController _scroll = ScrollController();

  ExamenTutor get _llave => (materia: widget.materia, guiaUrl: widget.guiaUrl);

  @override
  void dispose() {
    _pregunta.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _enviar(String texto) async {
    if (texto.trim().isEmpty) return;
    _pregunta.clear();
    final bool ok =
        await ref.read(tutorChatProvider(_llave).notifier).preguntar(texto);
    if (!ok && mounted && _pregunta.text.isEmpty) {
      _pregunta.text = texto; // Para reenviarla sin volver a escribir.
    }
    if (mounted && _scroll.hasClients) {
      await _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool configurado = ref.watch(clienteIaProvider).configurado;
    final bool conSesion = ref.watch(idCuentaActivaProvider) != null;
    final AsyncValue<GuiaOficial?> guia =
        ref.watch(guiaOficialProvider(widget.guiaUrl));
    final EstadoTutor estado = ref.watch(tutorChatProvider(_llave));

    String? impedimento;
    if (!configurado) {
      impedimento = 'El tutor no está configurado en esta versión de la app '
          '(falta la llave de DeepSeek al compilar).';
    } else if (!conSesion) {
      impedimento = 'Inicia sesión para usar el tutor.';
    } else if (guia.hasError) {
      impedimento = 'No se pudo cargar la guía. Revisa tu conexión.';
    } else if (guia.hasValue && !(guia.value?.sirve ?? false)) {
      impedimento = guia.value == null
          ? 'La guía de esta materia todavía no está lista. Intenta más tarde.'
          : 'La guía de esta materia no se puede leer automáticamente '
              '(puede ser una imagen escaneada).';
    }

    return Scaffold(
      appBar: AppBar(title: Text('Tutor · ${widget.materia}')),
      body: guia.isLoading
          ? const LoadingView(mensaje: 'Cargando la guía oficial…')
          : Column(
              children: <Widget>[
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    children: <Widget>[
                      const _Aviso(),
                      if (impedimento != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Card(
                            child: ListTile(
                              leading: const Icon(Icons.info_outline_rounded),
                              title: Text(impedimento),
                            ),
                          ),
                        )
                      else if (estado.mensajes.isEmpty) ...<Widget>[
                        const SizedBox(height: 12),
                        Text('Prueba con:',
                            style: Theme.of(context).textTheme.labelLarge),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            for (final String s in preguntasSugeridas)
                              ActionChip(
                                label: Text(s),
                                onPressed: () => _enviar(s),
                              ),
                          ],
                        ),
                      ],
                      for (final MensajeTutor m in estado.mensajes)
                        _Burbuja(mensaje: m),
                      if (estado.enviando)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Row(
                            children: <Widget>[
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                              SizedBox(width: 10),
                              Text('El tutor está escribiendo…'),
                            ],
                          ),
                        ),
                      if (estado.error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            estado.error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error),
                          ),
                        ),
                    ],
                  ),
                ),
                if (impedimento == null)
                  _CampoPregunta(
                    controlador: _pregunta,
                    restantes: ref.read(tutorChatProvider(_llave).notifier).restantes(),
                    enviando: estado.enviando,
                    onEnviar: _enviar,
                  ),
              ],
            ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Responde solo con la guía oficial del examen; si algo no viene ahí, te '
      'lo dirá. Puede equivocarse: verifica lo importante con tu profesor. '
      'Tus preguntas se envían al servicio DeepSeek.',
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
    );
  }
}

class _Burbuja extends StatelessWidget {
  const _Burbuja({required this.mensaje});

  final MensajeTutor mensaje;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final bool esAlumno = mensaje.rol == RolMensaje.alumno;
    return Align(
      alignment: esAlumno ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * (esAlumno ? 0.8 : 0.92),
        ),
        decoration: BoxDecoration(
          color: esAlumno ? esquema.primaryContainer : esquema.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: SelectableText(
          mensaje.texto,
          style: TextStyle(
            color: esAlumno ? esquema.onPrimaryContainer : esquema.onSurface,
          ),
        ),
      ),
    );
  }
}

class _CampoPregunta extends StatelessWidget {
  const _CampoPregunta({
    required this.controlador,
    required this.restantes,
    required this.enviando,
    required this.onEnviar,
  });

  final TextEditingController controlador;
  final int restantes;
  final bool enviando;
  final ValueChanged<String> onEnviar;

  @override
  Widget build(BuildContext context) {
    final bool puede = !enviando && restantes > 0;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              restantes > 0
                  ? 'Te quedan $restantes de $limitePreguntasDiarias preguntas hoy'
                  : 'Ya usaste tus $limitePreguntasDiarias preguntas de hoy',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: controlador,
                    enabled: puede,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Escribe tu duda sobre la guía…',
                      counterText: '',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: puede ? onEnviar : null,
                  ),
                ),
                IconButton.filled(
                  tooltip: 'Enviar',
                  onPressed: puede ? () => onEnviar(controlador.text) : null,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Acceso al tutor desde el detalle de un examen. Solo aparece si el examen
/// tiene guía oficial.
class TarjetaTutorIa extends StatelessWidget {
  const TarjetaTutorIa({super.key, required this.materia, required this.guiaUrl});

  final String materia;
  final String guiaUrl;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.smart_toy_outlined)),
        title: const Text(
          'Tutor con IA',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: const Text(
          'Pregunta sobre la guía oficial y practica con ejercicios',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TutorScreen(materia: materia, guiaUrl: guiaUrl),
          ),
        ),
      ),
    );
  }
}
