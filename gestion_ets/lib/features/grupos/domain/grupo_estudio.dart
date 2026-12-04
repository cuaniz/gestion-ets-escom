import '../../../core/moderacion/reportes.dart';
import '../../tips/domain/tip.dart' show claveMateria;

export '../../../core/moderacion/reportes.dart';
export '../../tips/domain/tip.dart' show claveMateria;

/// **Grupos de estudio (F3.2).** Un alumno crea un grupo para una materia
/// en un periodo ("Cálculo · 2026-2") y comparte el enlace de su grupo de
/// WhatsApp, Telegram o Discord. La app solo ayuda a encontrarse: no hay chat
/// dentro de la app.
///
/// - Los invitados ven que existen los grupos, pero **el enlace solo lo ven
///   las cuentas con sesión** (está en un documento aparte en Firestore).
/// - Se moderan igual que los tips: con [umbralReportes] reportes se ocultan
///   solos hasta que el administrador los revise.
class GrupoEstudio {
  const GrupoEstudio({
    required this.id,
    required this.materiaClave,
    required this.materia,
    required this.periodo,
    required this.nombre,
    required this.plataforma,
    required this.autor,
    required this.creadoEn,
    this.descripcion = '',
    this.miembros = const <String>[],
    this.reportantes = const <String>[],
    this.oculto = false,
    this.revisado = false,
  });

  final String id;

  /// Nombre de la materia normalizado (ver [claveMateria]).
  final String materiaClave;
  final String materia;

  /// Periodo del examen, p. ej. `2026-2`.
  final String periodo;
  final String nombre;
  final String descripcion;
  final PlataformaGrupo plataforma;

  /// `uid` de quien lo creó (no se muestra a los alumnos).
  final String autor;
  final DateTime creadoEn;

  /// Cuentas que dijeron "Me uní" (incluye al autor).
  final List<String> miembros;
  final List<String> reportantes;
  final bool oculto;
  final bool revisado;

  int get integrantes => miembros.length;
  int get reportes => reportantes.length;

  bool esDe(String? uid) => uid != null && autor == uid;
  bool tieneMiembro(String? uid) => uid != null && miembros.contains(uid);
  bool reportadoPor(String? uid) => uid != null && reportantes.contains(uid);

  GrupoEstudio copyWith({
    List<String>? miembros,
    List<String>? reportantes,
    bool? oculto,
    bool? revisado,
  }) =>
      GrupoEstudio(
        id: id,
        materiaClave: materiaClave,
        materia: materia,
        periodo: periodo,
        nombre: nombre,
        descripcion: descripcion,
        plataforma: plataforma,
        autor: autor,
        creadoEn: creadoEn,
        miembros: miembros ?? this.miembros,
        reportantes: reportantes ?? this.reportantes,
        oculto: oculto ?? this.oculto,
        revisado: revisado ?? this.revisado,
      );
}

/// Aplicaciones aceptadas para el enlace del grupo. Los prefijos deben
/// coincidir con `enlaceGrupoValido()` de `firestore.rules`.
enum PlataformaGrupo {
  whatsapp('WhatsApp', <String>['https://chat.whatsapp.com/']),
  telegram('Telegram', <String>['https://t.me/']),
  discord('Discord', <String>['https://discord.gg/', 'https://discord.com/invite/']);

  const PlataformaGrupo(this.etiqueta, this.prefijos);

  final String etiqueta;
  final List<String> prefijos;

  static PlataformaGrupo desdeNombre(String? nombre) => PlataformaGrupo.values
      .firstWhere((PlataformaGrupo p) => p.name == nombre,
          orElse: () => PlataformaGrupo.whatsapp);

  /// Plataforma del [enlace], o `null` si no es de una aceptada.
  static PlataformaGrupo? deEnlace(String enlace) {
    final String limpio = enlace.trim();
    for (final PlataformaGrupo p in PlataformaGrupo.values) {
      for (final String prefijo in p.prefijos) {
        if (limpio.startsWith(prefijo) && limpio.length > prefijo.length) {
          return p;
        }
      }
    }
    return null;
  }
}

const int largoMinimoNombreGrupo = 3;
const int largoMaximoNombreGrupo = 80;
const int largoMaximoDescripcionGrupo = 300;
const int largoMaximoEnlaceGrupo = 200;

/// Mensaje de error de los datos de un grupo nuevo, o `null` si son válidos.
String? validarGrupo({
  required String nombre,
  required String descripcion,
  required String enlace,
}) {
  final int largoNombre = nombre.trim().length;
  if (largoNombre < largoMinimoNombreGrupo) {
    return 'El nombre necesita al menos $largoMinimoNombreGrupo caracteres';
  }
  if (largoNombre > largoMaximoNombreGrupo) {
    return 'El nombre no puede pasar de $largoMaximoNombreGrupo caracteres';
  }
  if (descripcion.trim().length > largoMaximoDescripcionGrupo) {
    return 'La descripción no puede pasar de $largoMaximoDescripcionGrupo caracteres';
  }
  final String limpio = enlace.trim();
  if (limpio.length > largoMaximoEnlaceGrupo ||
      limpio.contains(' ') ||
      PlataformaGrupo.deEnlace(limpio) == null) {
    return 'Pega la invitación de WhatsApp (chat.whatsapp.com), '
        'Telegram (t.me) o Discord (discord.gg)';
  }
  return null;
}

/// Orden para los alumnos: los que tienen más integrantes primero y, si
/// empatan, los más recientes.
List<GrupoEstudio> ordenarGrupos(Iterable<GrupoEstudio> grupos) => grupos
    .toList()
  ..sort((GrupoEstudio a, GrupoEstudio b) {
    final int porIntegrantes = b.integrantes.compareTo(a.integrantes);
    return porIntegrantes != 0 ? porIntegrantes : b.creadoEn.compareTo(a.creadoEn);
  });

/// Orden para la moderación: ocultos sin revisar primero y luego por
/// reportes.
List<GrupoEstudio> ordenarGruposParaModerar(Iterable<GrupoEstudio> grupos) =>
    grupos.toList()
      ..sort((GrupoEstudio a, GrupoEstudio b) {
        int prioridad(GrupoEstudio g) => g.oculto && !g.revisado ? 0 : 1;
        final int porPrioridad = prioridad(a).compareTo(prioridad(b));
        if (porPrioridad != 0) return porPrioridad;
        final int porReportes = b.reportes.compareTo(a.reportes);
        return porReportes != 0 ? porReportes : b.creadoEn.compareTo(a.creadoEn);
      });

/// Contrato para guardar y leer grupos (Firestore; siempre en línea).
abstract interface class GruposRepository {
  /// `uid` de la cuenta con sesión en la nube, o `null` (invitado).
  String? get uidActual;

  /// Grupos visibles de una materia en un periodo ([ordenarGrupos]).
  Future<List<GrupoEstudio>> gruposDe({
    required String materiaClave,
    required String periodo,
  });

  /// Crea un grupo de la cuenta actual (queda como integrante). Lanza
  /// `ValidacionFailure` si los datos no son válidos.
  Future<void> crear({
    required String materia,
    required String periodo,
    required String nombre,
    required String descripcion,
    required String enlace,
  });

  /// Enlace de invitación (solo con sesión).
  Future<String> enlace(String grupoId);

  /// Agrega o quita a la cuenta actual de los integrantes.
  Future<void> alternarMiembro(GrupoEstudio grupo);

  /// Reporta el grupo (una vez por cuenta).
  Future<void> reportar(GrupoEstudio grupo);

  /// Borra el grupo y su enlace (su autor o el administrador).
  Future<void> eliminar(String id);

  /// Administrador: grupos con al menos un reporte.
  Future<List<GrupoEstudio>> reportados();

  /// Administrador: oculta o muestra un grupo; queda como revisado.
  Future<void> moderar(String id, {required bool oculto});
}
