import 'package:flutter/material.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/launcher_helper.dart';
import '../../../../core/widgets/error_view.dart';
import '../../domain/entities/examen.dart';

/// Abre el enlace de un material del profesor (proyecto o guía) y avisa con un
/// snackbar si no se pudo abrir.
Future<void> abrirMaterialProfesor(
  BuildContext context,
  String url,
  String nombre,
) async {
  try {
    await LauncherHelper.abrirUrl(
      url.trim(),
      mensajeError: 'No fue posible abrir el $nombre',
    );
  } on Failure catch (falla) {
    if (context.mounted) {
      mostrarErrorEnSnackbar(context, falla);
    }
  }
}

/// Resumen compacto para las tarjetas de examen: indica de un vistazo si el
/// profesor cargó **Proyecto**, **Guía** y **Nota** (como en la página de ETS
/// de ESCOM). Proyecto y Guía, si existen, se abren directamente al tocarlos.
class ResumenMaterialProfesor extends StatelessWidget {
  ResumenMaterialProfesor({super.key, required Examen examen})
      : examenes = <Examen>[examen];

  /// Resumen de una materia con varios horarios: un material cuenta como
  /// disponible si el profesor lo cargó en **cualquiera** de ellos.
  const ResumenMaterialProfesor.deVarios({super.key, required this.examenes});

  final List<Examen> examenes;

  String? _primerUrl(String Function(Examen) campo) {
    for (final Examen e in examenes) {
      final String url = campo(e).trim();
      if (url.isNotEmpty) {
        return url;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final String? proyecto = _primerUrl((Examen e) => e.proyectoUrl);
    final String? guia = _primerUrl((Examen e) => e.guiaUrl);
    final bool nota = examenes.any((Examen e) => e.tieneNota);

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        _Indicador(
          icono: Icons.assignment_outlined,
          etiqueta: 'Proyecto',
          disponible: proyecto != null,
          onTap: proyecto == null
              ? null
              : () => abrirMaterialProfesor(context, proyecto, 'proyecto'),
        ),
        _Indicador(
          icono: Icons.description_outlined,
          etiqueta: 'Guía',
          disponible: guia != null,
          onTap: guia == null
              ? null
              : () => abrirMaterialProfesor(context, guia, 'guía'),
        ),
        _Indicador(
          icono: Icons.sticky_note_2_outlined,
          etiqueta: 'Nota',
          disponible: nota,
        ),
      ],
    );
  }
}

class _Indicador extends StatelessWidget {
  const _Indicador({
    required this.icono,
    required this.etiqueta,
    required this.disponible,
    this.onTap,
  });

  final IconData icono;
  final String etiqueta;
  final bool disponible;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final Color fondo = disponible
        ? esquema.secondaryContainer
        : esquema.surfaceContainerHighest.withValues(alpha: 0.6);
    final Color color =
        disponible ? esquema.onSecondaryContainer : esquema.outline;

    final Widget contenido = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icono, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            etiqueta,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: disponible ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            disponible ? Icons.check_rounded : Icons.remove_rounded,
            size: 14,
            color: color,
          ),
        ],
      ),
    );

    return Semantics(
      label: disponible
          ? '$etiqueta disponible'
          : '$etiqueta: el profesor no lo ha cargado',
      button: onTap != null,
      excludeSemantics: true,
      child: Material(
        color: fondo,
        borderRadius: BorderRadius.circular(8),
        child: onTap == null
            ? contenido
            : InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onTap,
                child: contenido,
              ),
      ),
    );
  }
}

/// Sección completa del **material del profesor** para el detalle del ETS:
/// Proyecto, Guía (con botón para abrir) y la Nota del profesor; cuando algo
/// no se ha cargado lo dice explícitamente.
class SeccionMaterialProfesor extends StatelessWidget {
  const SeccionMaterialProfesor({super.key, required this.examen});

  final Examen examen;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.folder_open_rounded, color: esquema.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Material del profesor',
                    style: texto.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            if (!examen.tieneMaterialProfesor) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                'El profesor aún no ha cargado proyecto, guía ni nota para este ETS. '
                'Revisa de nuevo cerca de la fecha.',
                style: texto.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 6),
            _filaEnlace(
              context,
              icono: Icons.assignment_outlined,
              titulo: 'Proyecto',
              url: examen.proyectoUrl,
              nombre: 'proyecto',
            ),
            _filaEnlace(
              context,
              icono: Icons.description_outlined,
              titulo: 'Guía de estudio',
              url: examen.guiaUrl,
              nombre: 'guía',
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.sticky_note_2_outlined,
                color: examen.tieneNota ? esquema.primary : esquema.outline,
              ),
              title: const Text('Nota'),
              subtitle: Text(
                examen.tieneNota ? examen.notaProfesor : 'Sin nota del profesor',
                style: examen.tieneNota
                    ? null
                    : TextStyle(color: esquema.outline),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filaEnlace(
    BuildContext context, {
    required IconData icono,
    required String titulo,
    required String url,
    required String nombre,
  }) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final bool disponible = url.trim().isNotEmpty;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icono, color: disponible ? esquema.primary : esquema.outline),
      title: Text(titulo),
      subtitle: Text(
        disponible ? 'Disponible · toca para abrir' : 'El profesor aún no lo carga',
        style: disponible ? null : TextStyle(color: esquema.outline),
      ),
      trailing: disponible ? const Icon(Icons.open_in_new_rounded) : null,
      onTap: disponible ? () => abrirMaterialProfesor(context, url, nombre) : null,
    );
  }
}
