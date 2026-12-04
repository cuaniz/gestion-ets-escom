import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';

/// Punto único de acceso a la base de datos local **sqflite**.
///
/// Es la pieza central de la estrategia *offline-first*: toda la oferta de
/// exámenes y los catálogos (Carreras, Salones) se reflejan aquí para que la
/// app funcione con conectividad limitada o nula.
class AppDatabase {
  AppDatabase._interna();

  static final AppDatabase instancia = AppDatabase._interna();

  Database? _bd;

  Future<Database> get bd async {
    final Database? actual = _bd;
    if (actual != null) {
      return actual;
    }
    final Database creada = await _abrir();
    _bd = creada;
    return creada;
  }

  Future<Database> _abrir() async {
    final String rutaBase = await getDatabasesPath();
    final String ruta = p.join(rutaBase, AppConstants.databaseName);

    return openDatabase(
      ruta,
      version: AppConstants.databaseVersion,
      onConfigure: (Database db) => db.execute('PRAGMA foreign_keys = ON'),
      onUpgrade: (Database db, int versionAnterior, int versionNueva) async {
        // Migración incremental: cada salto de versión añade lo que falte sin
        // borrar la caché ya existente (carreras, salones, exámenes).
        if (versionAnterior < 2) {
          await _crearTablaEventosAgenda(db);
        }
        if (versionAnterior < 3) {
          await db.execute(
            "ALTER TABLE ${AppConstants.tableExamenes} ADD COLUMN tipo_periodo TEXT NOT NULL DEFAULT 'Ordinario'",
          );
          await db.execute(
            "ALTER TABLE ${AppConstants.tableExamenes} ADD COLUMN academia TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE ${AppConstants.tableExamenes} ADD COLUMN indicaciones TEXT NOT NULL DEFAULT ''",
          );
        }
        if (versionAnterior < 4) {
          await _crearTablaUsuarios(db);
        }
        if (versionAnterior < 5) {
          await db.execute(
            "ALTER TABLE ${AppConstants.tableExamenes} ADD COLUMN estado_sync TEXT NOT NULL DEFAULT 'sincronizado'",
          );
        }
        if (versionAnterior < 6) {
          for (final String columna in <String>[
            'proyecto_url',
            'guia_url',
            'nota_profesor',
          ]) {
            await db.execute(
              "ALTER TABLE ${AppConstants.tableExamenes} ADD COLUMN $columna TEXT NOT NULL DEFAULT ''",
            );
          }
        }
        if (versionAnterior < 7) {
          for (final String columna in columnasTextoV7) {
            await db.execute(
              "ALTER TABLE ${AppConstants.tableExamenes} ADD COLUMN $columna TEXT NOT NULL DEFAULT ''",
            );
          }
          await db.execute(
            'ALTER TABLE ${AppConstants.tableExamenes} ADD COLUMN requiere_proyecto INTEGER',
          );
          await db.execute(
            'ALTER TABLE ${AppConstants.tableExamenes} ADD COLUMN requiere_correo INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (versionAnterior < 8) {
          // Si la tabla se creó en este mismo upgrade (desde < v4) ya trae la
          // columna; por eso se agrega solo si falta.
          await _agregarColumnaSiFalta(
            db,
            AppConstants.tableUsuarios,
            'uid_nube',
            "TEXT NOT NULL DEFAULT ''",
          );
        }
        if (versionAnterior < 9) {
          // Historial de cambios del calendario oficial (F2.1), en JSON.
          await _agregarColumnaSiFalta(
            db,
            AppConstants.tableExamenes,
            'cambios',
            "TEXT NOT NULL DEFAULT ''",
          );
        }
      },
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE ${AppConstants.tableCarreras} (
            id TEXT PRIMARY KEY,
            clave TEXT NOT NULL,
            nombre TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE ${AppConstants.tableSalones} (
            id TEXT PRIMARY KEY,
            nombre TEXT NOT NULL,
            edificio TEXT NOT NULL,
            direccion_mapa TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE ${AppConstants.tableExamenes} (
            id TEXT PRIMARY KEY,
            unidad_aprendizaje TEXT NOT NULL,
            carrera_id TEXT NOT NULL,
            carrera_nombre TEXT NOT NULL,
            semestre INTEGER NOT NULL,
            fecha TEXT NOT NULL,
            turno TEXT NOT NULL,
            salon_id TEXT NOT NULL,
            salon_nombre TEXT NOT NULL,
            profesor_evaluador TEXT NOT NULL,
            tipo_periodo TEXT NOT NULL DEFAULT 'Ordinario',
            academia TEXT NOT NULL DEFAULT '',
            indicaciones TEXT NOT NULL DEFAULT '',
            estado_sync TEXT NOT NULL DEFAULT 'sincronizado',
            proyecto_url TEXT NOT NULL DEFAULT '',
            guia_url TEXT NOT NULL DEFAULT '',
            nota_profesor TEXT NOT NULL DEFAULT '',
            plan TEXT NOT NULL DEFAULT '',
            periodo TEXT NOT NULL DEFAULT '',
            coordinador_correo TEXT NOT NULL DEFAULT '',
            salon_anterior TEXT NOT NULL DEFAULT '',
            requiere_proyecto INTEGER,
            requiere_correo INTEGER NOT NULL DEFAULT 0,
            cambios TEXT NOT NULL DEFAULT ''
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_examenes_carrera ON ${AppConstants.tableExamenes} (carrera_id)',
        );
        await db.execute(
          'CREATE INDEX idx_examenes_semestre ON ${AppConstants.tableExamenes} (semestre)',
        );

        await _crearTablaEventosAgenda(db);
        await _crearTablaUsuarios(db);
      },
    );
  }

  /// Columnas de texto que agrega la versión 7 (datos del calendario oficial).
  static const List<String> columnasTextoV7 = <String>[
    'plan',
    'periodo',
    'coordinador_correo',
    'salon_anterior',
  ];

  static Future<void> _agregarColumnaSiFalta(
    Database db,
    String tabla,
    String columna,
    String definicion,
  ) async {
    final List<Map<String, Object?>> columnas =
        await db.rawQuery('PRAGMA table_info($tabla)');
    if (columnas.any((Map<String, Object?> c) => c['name'] == columna)) {
      return;
    }
    await db.execute('ALTER TABLE $tabla ADD COLUMN $columna $definicion');
  }

  /// Tabla local de **usuarios registrados** (autenticación offline-first con
  /// contraseñas y respuestas de seguridad guardadas como hash PBKDF2 con sal).
  static Future<void> _crearTablaUsuarios(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${AppConstants.tableUsuarios} (
        id TEXT PRIMARY KEY,
        correo TEXT NOT NULL UNIQUE,
        nombre_usuario TEXT NOT NULL,
        nombre_completo TEXT NOT NULL,
        boleta TEXT NOT NULL DEFAULT '',
        rol TEXT NOT NULL,
        avatar_path TEXT NOT NULL DEFAULT '',
        contrasena_hash TEXT NOT NULL,
        pregunta_seguridad TEXT NOT NULL DEFAULT '',
        respuesta_seguridad_hash TEXT NOT NULL DEFAULT '',
        creado_en TEXT NOT NULL,
        uid_nube TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_usuarios_correo ON ${AppConstants.tableUsuarios} (correo)',
    );
  }

  /// Tabla del **calendario personal**: los ETS que el propio usuario captura
  /// y visualiza dentro de la app (independientes de la oferta oficial).
  /// Se define aparte para reutilizarla tanto en `onCreate` (instalación
  /// nueva) como en `onUpgrade` (migración de la v1).
  static Future<void> _crearTablaEventosAgenda(Database db) async {
    await db.execute('''
      CREATE TABLE ${AppConstants.tableEventosAgenda} (
        id TEXT PRIMARY KEY,
        titulo TEXT NOT NULL,
        fecha TEXT NOT NULL,
        salon TEXT NOT NULL DEFAULT '',
        profesor TEXT NOT NULL DEFAULT '',
        notas TEXT NOT NULL DEFAULT '',
        recordatorio INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_eventos_agenda_fecha ON ${AppConstants.tableEventosAgenda} (fecha)',
    );
  }

  /// Reemplaza por completo el contenido de [tabla] dentro de una
  /// transacción — usado al sincronizar la caché con el backend.
  Future<void> reemplazarTabla(String tabla, List<Map<String, dynamic>> filas) async {
    final Database basededatos = await bd;
    await basededatos.transaction((Transaction txn) async {
      await txn.delete(tabla);
      for (final Map<String, dynamic> fila in filas) {
        await txn.insert(tabla, fila, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<void> cerrar() async {
    final Database? actual = _bd;
    if (actual != null) {
      await actual.close();
      _bd = null;
    }
  }
}
