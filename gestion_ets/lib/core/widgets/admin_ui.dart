import 'package:flutter/material.dart';

/// Piezas visuales que comparten las pantallas del administrador, para que
/// todas se vean igual: tarjetas con borde suave, etiquetas pequeñas con
/// datos, etiquetas de estado, encabezados de grupo, secciones de
/// formulario y el mensaje de "lista vacía".

/// Tarjeta de una lista del administrador (una materia, un aviso, un
/// periodo…). Con [resaltada] se pinta del color principal, p. ej. justo
/// después de guardarla.
class TarjetaAdmin extends StatelessWidget {
  const TarjetaAdmin({
    super.key,
    required this.child,
    this.onTap,
    this.resaltada = false,
    this.margen = const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    this.relleno = const EdgeInsets.fromLTRB(14, 12, 10, 12),
    this.flecha = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool resaltada;
  final EdgeInsetsGeometry margen;
  final EdgeInsetsGeometry relleno;

  /// Muestra la flecha ">" a la derecha cuando la tarjeta se puede tocar.
  final bool flecha;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: margen,
      decoration: BoxDecoration(
        color:
            resaltada ? esquema.primaryContainer : esquema.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: resaltada ? esquema.primary : esquema.outlineVariant,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: relleno,
            child: Row(
              children: <Widget>[
                Expanded(child: child),
                if (onTap != null && flecha)
                  Icon(Icons.chevron_right_rounded, color: esquema.outline),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Título de una tarjeta, con el estilo de todas las listas.
class TituloTarjeta extends StatelessWidget {
  const TituloTarjeta(this.texto, {super.key, this.tachado = false});

  final String texto;

  /// Para lo que está oculto o desactivado.
  final bool tachado;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Text(
      texto,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: tachado ? esquema.outline : null,
            decoration: tachado ? TextDecoration.lineThrough : null,
          ),
    );
  }
}

/// Fila de etiquetas debajo del título de una tarjeta.
class EtiquetasTarjeta extends StatelessWidget {
  const EtiquetasTarjeta({super.key, required this.etiquetas});

  final List<Widget> etiquetas;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 6, runSpacing: 6, children: etiquetas),
    );
  }
}

/// Etiqueta pequeña con un dato (carrera, horario, salón, fecha…). Si el
/// texto está vacío no ocupa espacio.
class EtiquetaDato extends StatelessWidget {
  const EtiquetaDato({super.key, required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    if (texto.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: esquema.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icono, size: 14, color: esquema.onSurfaceVariant),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              texto,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: esquema.onSurfaceVariant,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Qué tan llamativa es una [EtiquetaEstado].
enum TonoEstado { principal, alerta, neutro }

/// Etiqueta de estado con texto: "Corregida", "Oculta", "Fijado",
/// "Vigente"…
class EtiquetaEstado extends StatelessWidget {
  const EtiquetaEstado({
    super.key,
    required this.texto,
    required this.icono,
    this.tono = TonoEstado.principal,
  });

  final String texto;
  final IconData icono;
  final TonoEstado tono;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final (Color fondo, Color color) = switch (tono) {
      TonoEstado.principal => (esquema.primary, esquema.onPrimary),
      TonoEstado.alerta => (esquema.error, esquema.onError),
      TonoEstado.neutro => (
          esquema.secondaryContainer,
          esquema.onSecondaryContainer
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icono, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            texto,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

/// Encabezado de un grupo dentro de una lista ("Viernes 28 de agosto ·
/// 170 materias", "Fijados", "Anteriores"…).
class EncabezadoGrupo extends StatelessWidget {
  const EncabezadoGrupo({
    super.key,
    required this.icono,
    required this.titulo,
    this.detalle = '',
  });

  final IconData icono;
  final String titulo;

  /// Texto pequeño a la derecha, p. ej. cuántos elementos hay.
  final String detalle;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Row(
        children: <Widget>[
          Icon(icono, size: 20, color: esquema.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              titulo,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: esquema.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          if (detalle.isNotEmpty)
            Text(detalle, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Sección de un formulario: un título con ícono y los campos dentro de
/// una tarjeta, para que los formularios largos se lean por partes.
class SeccionFormulario extends StatelessWidget {
  const SeccionFormulario({
    super.key,
    required this.icono,
    required this.titulo,
    required this.children,
    this.descripcion = '',
  });

  final IconData icono;
  final String titulo;
  final String descripcion;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme textos = Theme.of(context).textTheme;
    // Material (y no un Container con color) para que los interruptores y
    // las filas que se tocan dentro de la sección muestren su animación.
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: esquema.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: esquema.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(icono, size: 20, color: esquema.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      titulo,
                      style: textos.titleSmall?.copyWith(
                        color: esquema.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (descripcion.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    descripcion,
                    style: textos.bodySmall?.copyWith(
                      color: esquema.onSurfaceVariant,
                    ),
                  ),
                ),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// Mensaje centrado con un ícono para cuando una lista no tiene nada.
class VistaVacia extends StatelessWidget {
  const VistaVacia({super.key, required this.icono, required this.mensaje});

  final IconData icono;
  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icono, size: 48, color: esquema.outline),
          const SizedBox(height: 12),
          Text(
            mensaje,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: esquema.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}
