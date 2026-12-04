// Pruebas de las reglas de seguridad (firestore.rules) con el emulador.
// Ejecutar desde esta carpeta:  npm install  y luego  npm test
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  addDoc,
  arrayRemove,
  arrayUnion,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

let entorno;

const perfilEstudiante = (correo) => ({
  nombreCompleto: 'Ana',
  correo,
  boleta: '',
  rol: 'estudiante',
});

before(async () => {
  entorno = await initializeTestEnvironment({
    projectId: 'demo-gestion-ets',
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

after(async () => {
  await entorno.cleanup();
});

beforeEach(async () => {
  await entorno.clearFirestore();
  // Datos iniciales sin pasar por las reglas: una admin y un alumno.
  await entorno.withSecurityRulesDisabled(async (contexto) => {
    const db = contexto.firestore();
    await setDoc(doc(db, 'usuarios/admin'), {
      ...perfilEstudiante('admin@example.test'),
      rol: 'administrador',
    });
    await setDoc(doc(db, 'usuarios/beto'), perfilEstudiante('beto@example.test'));
    await setDoc(doc(db, 'examenes/e1'), { materia: 'Cálculo', salon: '4113' });
  });
});

const como = (uid, correo) =>
  entorno.authenticatedContext(uid, { email: correo }).firestore();

describe('usuarios', () => {
  test('una cuenta crea su perfil como estudiante', async () => {
    const db = como('ana', 'ana@example.test');
    await assertSucceeds(
      setDoc(doc(db, 'usuarios/ana'), perfilEstudiante('ana@example.test')),
    );
  });

  test('nadie puede registrarse como administrador', async () => {
    const db = como('ana', 'ana@example.test');
    await assertFails(
      setDoc(doc(db, 'usuarios/ana'), {
        ...perfilEstudiante('ana@example.test'),
        rol: 'administrador',
      }),
    );
  });

  test('no se puede crear el perfil de otra cuenta ni con otro correo', async () => {
    const db = como('ana', 'ana@example.test');
    await assertFails(
      setDoc(doc(db, 'usuarios/otra'), perfilEstudiante('ana@example.test')),
    );
    await assertFails(
      setDoc(doc(db, 'usuarios/ana'), perfilEstudiante('falso@example.test')),
    );
  });

  test('un alumno edita sus datos pero no su rol', async () => {
    const db = como('beto', 'beto@example.test');
    await assertSucceeds(
      updateDoc(doc(db, 'usuarios/beto'), { nombreCompleto: 'Beto B.' }),
    );
    await assertFails(
      updateDoc(doc(db, 'usuarios/beto'), { rol: 'administrador' }),
    );
  });

  test('un alumno no lee ni edita el perfil de otro', async () => {
    const db = como('beto', 'beto@example.test');
    await assertFails(getDoc(doc(db, 'usuarios/admin')));
    await assertFails(
      updateDoc(doc(db, 'usuarios/admin'), { nombreCompleto: 'X' }),
    );
  });

  test('un administrador puede cambiar el rol de otra cuenta', async () => {
    const db = como('admin', 'admin@example.test');
    await assertSucceeds(getDoc(doc(db, 'usuarios/beto')));
    await assertSucceeds(
      updateDoc(doc(db, 'usuarios/beto'), { rol: 'administrador' }),
    );
  });
});

describe('calendario y contenido público', () => {
  test('cualquiera lee el calendario, incluso sin sesión', async () => {
    const invitado = entorno.unauthenticatedContext().firestore();
    await assertSucceeds(getDoc(doc(invitado, 'examenes/e1')));
  });

  test('solo un administrador lo edita', async () => {
    await assertFails(
      setDoc(doc(como('beto', 'beto@example.test'), 'examenes/e2'), { a: 1 }),
    );
    await assertFails(
      setDoc(doc(entorno.unauthenticatedContext().firestore(), 'avisos/a1'), {
        a: 1,
      }),
    );
    await assertSucceeds(
      setDoc(doc(como('admin', 'admin@example.test'), 'avisos/a1'), avisoValido()),
    );
  });

  test('la bitácora del scraper solo la leen administradores', async () => {
    await assertFails(
      getDoc(doc(como('beto', 'beto@example.test'), 'bitacora_scraper/x')),
    );
    await assertSucceeds(
      getDoc(doc(como('admin', 'admin@example.test'), 'bitacora_scraper/x')),
    );
    await assertFails(
      setDoc(doc(como('admin', 'admin@example.test'), 'bitacora_scraper/x'), {
        a: 1,
      }),
    );
  });
});

const avisoValido = (cambios = {}) => ({
  titulo: 'Inscripción a ETS',
  texto: 'Del 5 al 9 de enero en ventanilla.',
  fecha: Timestamp.fromDate(new Date('2027-01-02T12:00:00Z')),
  enlace: 'https://www.facebook.com/escomipnmx',
  fijado: true,
  fechasClave: [{ tipo: 'inscripcion', descripcion: 'Inicio', fecha: '2027-01-05' }],
  ...cambios,
});

describe('correcciones del calendario', () => {
  const admin = () => como('admin', 'admin@example.test');

  test('un administrador corrige u oculta un examen', async () => {
    await assertSucceeds(
      updateDoc(doc(admin(), 'examenes/e1'), {
        correcciones: { salon: '2105' },
        oculto: false,
        corregidoPor: 'admin',
      }),
    );
    await assertSucceeds(updateDoc(doc(admin(), 'examenes/e1'), { oculto: true }));
  });

  test('ni el administrador cambia los datos oficiales, crea ni borra exámenes', async () => {
    await assertFails(updateDoc(doc(admin(), 'examenes/e1'), { salon: '2105' }));
    await assertFails(updateDoc(doc(admin(), 'examenes/e1'), { correcciones: 'x' }));
    await assertFails(setDoc(doc(admin(), 'examenes/nuevo'), { materia: 'X' }));
    await assertFails(deleteDoc(doc(admin(), 'examenes/e1')));
  });

  test('un alumno no corrige', async () => {
    await assertFails(
      updateDoc(doc(como('beto', 'beto@example.test'), 'examenes/e1'), {
        correcciones: { salon: '2105' },
      }),
    );
  });
});

describe('avisos y periodos', () => {
  const admin = () => como('admin', 'admin@example.test');

  test('un aviso debe tener título, texto, fecha y campos conocidos', async () => {
    await assertFails(setDoc(doc(admin(), 'avisos/a2'), avisoValido({ titulo: '' })));
    await assertFails(setDoc(doc(admin(), 'avisos/a2'), avisoValido({ fijado: 'sí' })));
    await assertFails(setDoc(doc(admin(), 'avisos/a2'), avisoValido({ extra: 1 })));
    await assertSucceeds(setDoc(doc(admin(), 'avisos/a2'), avisoValido()));
    await assertSucceeds(deleteDoc(doc(admin(), 'avisos/a2')));
  });

  test('cualquiera lee avisos; solo el administrador los borra', async () => {
    await entorno.withSecurityRulesDisabled(async (c) => {
      await setDoc(doc(c.firestore(), 'avisos/a3'), avisoValido());
    });
    await assertSucceeds(getDoc(doc(entorno.unauthenticatedContext().firestore(), 'avisos/a3')));
    await assertFails(deleteDoc(doc(como('beto', 'beto@example.test'), 'avisos/a3')));
  });

  test('el administrador crea y edita periodos; un alumno no', async () => {
    await assertSucceeds(
      setDoc(doc(admin(), 'periodos/2027-1-ordinario'), {
        periodo: '2027-1',
        tipoPeriodo: 'ordinario',
        inscripcionInicio: '2027-01-05',
      }),
    );
    await assertFails(
      setDoc(doc(como('beto', 'beto@example.test'), 'periodos/2027-1-ordinario'), {
        periodo: '2027-1',
      }),
    );
  });
});

describe('respaldo de Mis ETS', () => {
  const respaldo = { favoritos: ['e1'], seguimientos: { e1: { paso: 'pagado' } } };

  test('cada cuenta lee y escribe solo el suyo', async () => {
    const beto = como('beto', 'beto@example.test');
    await assertSucceeds(setDoc(doc(beto, 'usuarios/beto/respaldo/mis_ets'), respaldo));
    await assertSucceeds(getDoc(doc(beto, 'usuarios/beto/respaldo/mis_ets')));
    await assertFails(getDoc(doc(como('ana', 'ana@example.test'), 'usuarios/beto/respaldo/mis_ets')));
    await assertFails(
      setDoc(doc(como('ana', 'ana@example.test'), 'usuarios/beto/respaldo/mis_ets'), respaldo),
    );
    await assertFails(
      getDoc(doc(entorno.unauthenticatedContext().firestore(), 'usuarios/beto/respaldo/mis_ets')),
    );
  });

  test('solo acepta los campos del respaldo', async () => {
    const beto = como('beto', 'beto@example.test');
    await assertFails(
      setDoc(doc(beto, 'usuarios/beto/respaldo/mis_ets'), { ...respaldo, rol: 'administrador' }),
    );
    await assertFails(
      setDoc(doc(beto, 'usuarios/beto/respaldo/mis_ets'), { ...respaldo, favoritos: 'e1' }),
    );
  });

  test('acepta los planes de estudio como mapa', async () => {
    const beto = como('beto', 'beto@example.test');
    const planesEstudio = {
      e1: { creadoEn: '2026-12-04T00:00:00Z', temas: [{ id: 't1', titulo: 'Procesos', estudiado: false }] },
    };
    await assertSucceeds(
      setDoc(doc(beto, 'usuarios/beto/respaldo/mis_ets'), { ...respaldo, planesEstudio }),
    );
    await assertFails(
      setDoc(doc(beto, 'usuarios/beto/respaldo/mis_ets'), { ...respaldo, planesEstudio: 'texto' }),
    );
  });
});

describe('tips por materia', () => {
  const tipNuevo = (autor, extra = {}) => ({
    materiaClave: 'calculo',
    materia: 'Cálculo',
    texto: 'Practica los ejercicios de la guía.',
    autor,
    creadoEn: serverTimestamp(),
    votantes: [],
    reportantes: [],
    oculto: false,
    revisado: false,
    ...extra,
  });

  // Tip guardado sin reglas (como si ya existiera).
  const sembrar = (datos) =>
    entorno.withSecurityRulesDisabled((contexto) =>
      setDoc(doc(contexto.firestore(), 'tips/t1'), {
        ...tipNuevo('ana'),
        creadoEn: Timestamp.now(),
        ...datos,
      }),
    );

  test('con cuenta se publica un tip propio; sin cuenta no', async () => {
    const beto = como('beto', 'beto@example.test');
    await assertSucceeds(addDoc(collection(beto, 'tips'), tipNuevo('beto')));
    await assertFails(addDoc(collection(beto, 'tips'), tipNuevo('ana')));
    await assertFails(
      addDoc(collection(entorno.unauthenticatedContext().firestore(), 'tips'), tipNuevo('beto')),
    );
  });

  test('no se publica con votos, oculto, texto corto o campos extra', async () => {
    const beto = como('beto', 'beto@example.test');
    const tips = collection(beto, 'tips');
    await assertFails(addDoc(tips, tipNuevo('beto', { votantes: ['beto'] })));
    await assertFails(addDoc(tips, tipNuevo('beto', { oculto: true })));
    await assertFails(addDoc(tips, tipNuevo('beto', { texto: 'corto' })));
    await assertFails(addDoc(tips, tipNuevo('beto', { rol: 'administrador' })));
    await assertFails(addDoc(tips, tipNuevo('beto', { creadoEn: Timestamp.now() })));
  });

  test('invitados leen los visibles; los ocultos solo el autor y el admin', async () => {
    await sembrar({ oculto: true });
    const invitado = entorno.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(invitado, 'tips/t1')));
    await assertFails(getDoc(doc(como('beto', 'beto@example.test'), 'tips/t1')));
    await assertSucceeds(getDoc(doc(como('ana', 'ana@example.test'), 'tips/t1')));
    await assertSucceeds(getDoc(doc(como('admin', 'admin@example.test'), 'tips/t1')));

    // La consulta de la app (filtrando visibles) sí la puede hacer un invitado.
    await assertSucceeds(
      getDocs(query(collection(invitado, 'tips'),
        where('materiaClave', '==', 'calculo'), where('oculto', '==', false))),
    );
    await assertFails(
      getDocs(query(collection(invitado, 'tips'), where('materiaClave', '==', 'calculo'))),
    );
  });

  test('cada cuenta agrega o quita solo su voto, y no en su propio tip', async () => {
    await sembrar({ votantes: ['carla'] });
    const beto = como('beto', 'beto@example.test');
    const t = doc(beto, 'tips/t1');
    await assertSucceeds(updateDoc(t, { votantes: arrayUnion('beto') }));
    await assertSucceeds(updateDoc(t, { votantes: arrayRemove('beto') }));
    await assertFails(updateDoc(t, { votantes: arrayUnion('otra') }));
    await assertFails(updateDoc(t, { votantes: arrayRemove('carla') }));
    await assertFails(updateDoc(t, { votantes: ['carla', 'beto', 'beto2'] }));
    await assertFails(updateDoc(t, { votantes: arrayUnion('beto'), texto: 'Cambiado por otro alumno' }));
    await assertFails(
      updateDoc(doc(como('ana', 'ana@example.test'), 'tips/t1'), { votantes: arrayUnion('ana') }),
    );
  });

  test('reportar: una vez por cuenta y el tercero lo oculta', async () => {
    await sembrar({ reportantes: ['carla', 'dani'] });
    const beto = como('beto', 'beto@example.test');
    const t = doc(beto, 'tips/t1');
    // Con el tercer reporte tiene que quedar oculto.
    await assertFails(updateDoc(t, { reportantes: ['carla', 'dani', 'beto'], oculto: false }));
    await assertFails(updateDoc(t, { reportantes: ['carla', 'dani', 'otra'], oculto: true }));
    await assertSucceeds(updateDoc(t, { reportantes: ['carla', 'dani', 'beto'], oculto: true }));
  });

  test('con menos de 3 reportes un alumno no lo puede ocultar', async () => {
    await sembrar({});
    const t = doc(como('beto', 'beto@example.test'), 'tips/t1');
    await assertFails(updateDoc(t, { reportantes: ['beto'], oculto: true }));
    await assertFails(updateDoc(t, { oculto: true }));
    await assertSucceeds(updateDoc(t, { reportantes: ['beto'], oculto: false }));
    await assertFails(updateDoc(t, { reportantes: ['beto', 'beto'], oculto: false }));
  });

  test('revisado por el admin, los reportes ya no lo ocultan', async () => {
    await sembrar({ reportantes: ['carla', 'dani'], revisado: true });
    const t = doc(como('beto', 'beto@example.test'), 'tips/t1');
    await assertFails(updateDoc(t, { reportantes: ['carla', 'dani', 'beto'], oculto: true }));
    await assertSucceeds(updateDoc(t, { reportantes: ['carla', 'dani', 'beto'], oculto: false }));
  });

  test('solo el admin modera y borran el autor o el admin', async () => {
    await sembrar({ reportantes: ['a', 'b', 'c'], oculto: true });
    const admin = doc(como('admin', 'admin@example.test'), 'tips/t1');
    await assertFails(
      updateDoc(doc(como('beto', 'beto@example.test'), 'tips/t1'), { oculto: false, revisado: true }),
    );
    await assertFails(updateDoc(admin, { oculto: false, revisado: true, texto: 'Editado por admin' }));
    await assertSucceeds(updateDoc(admin, { oculto: false, revisado: true }));

    await assertFails(deleteDoc(doc(como('beto', 'beto@example.test'), 'tips/t1')));
    await assertSucceeds(deleteDoc(doc(como('ana', 'ana@example.test'), 'tips/t1')));
    await sembrar({});
    await assertSucceeds(deleteDoc(admin));
  });
});

describe('grupos de estudio', () => {
  const grupoNuevo = (autor, extra = {}) => ({
    materiaClave: 'calculo',
    materia: 'Cálculo',
    periodo: '2026-2',
    nombre: 'Repaso en las tardes',
    descripcion: '',
    plataforma: 'whatsapp',
    autor,
    creadoEn: serverTimestamp(),
    miembros: [autor],
    reportantes: [],
    oculto: false,
    revisado: false,
    ...extra,
  });

  // Crea el grupo y su enlace en un lote, como la app.
  const crear = (db, id, grupo, enlace = 'https://chat.whatsapp.com/AbC123') => {
    const lote = writeBatch(db);
    lote.set(doc(db, `grupos/${id}`), grupo);
    if (enlace !== null) lote.set(doc(db, `grupos/${id}/privado/enlace`), { enlace });
    return lote.commit();
  };

  const sembrar = (datos = {}) =>
    entorno.withSecurityRulesDisabled(async (contexto) => {
      const db = contexto.firestore();
      await setDoc(doc(db, 'grupos/g1'), {
        ...grupoNuevo('ana'),
        creadoEn: Timestamp.now(),
        ...datos,
      });
      await setDoc(doc(db, 'grupos/g1/privado/enlace'), {
        enlace: 'https://chat.whatsapp.com/AbC123',
      });
    });

  test('con cuenta se crea un grupo junto con su enlace', async () => {
    const beto = como('beto', 'beto@example.test');
    await assertSucceeds(crear(beto, 'g2', grupoNuevo('beto')));
    await assertSucceeds(
      crear(beto, 'g3', grupoNuevo('beto', { plataforma: 'discord' }), 'https://discord.gg/xyz'),
    );
    // Sin enlace, a nombre de otro o sin sesión: no.
    await assertFails(crear(beto, 'g4', grupoNuevo('beto'), null));
    await assertFails(crear(beto, 'g5', grupoNuevo('ana')));
    await assertFails(
      crear(entorno.unauthenticatedContext().firestore(), 'g6', grupoNuevo('beto')),
    );
  });

  test('el enlace debe ser de la plataforma indicada', async () => {
    const beto = como('beto', 'beto@example.test');
    await assertFails(crear(beto, 'g2', grupoNuevo('beto'), 'https://sitio-raro.com/abc'));
    await assertFails(crear(beto, 'g3', grupoNuevo('beto'), 'https://t.me/abc'));
    await assertFails(crear(beto, 'g4', grupoNuevo('beto'), 'https://chat.whatsapp.com/'));
    await assertFails(
      crear(beto, 'g5', grupoNuevo('beto', { plataforma: 'facebook' }), 'https://facebook.com/x'),
    );
  });

  test('no se crea con datos de más o inválidos', async () => {
    const beto = como('beto', 'beto@example.test');
    await assertFails(crear(beto, 'g2', grupoNuevo('beto', { miembros: ['beto', 'ana'] })));
    await assertFails(crear(beto, 'g3', grupoNuevo('beto', { nombre: 'ab' })));
    await assertFails(crear(beto, 'g4', grupoNuevo('beto', { periodo: '' })));
    await assertFails(crear(beto, 'g5', grupoNuevo('beto', { oculto: true })));
    await assertFails(crear(beto, 'g6', grupoNuevo('beto', { rol: 'administrador' })));
  });

  test('invitados ven el grupo, pero el enlace solo las cuentas con sesión', async () => {
    await sembrar();
    const invitado = entorno.unauthenticatedContext().firestore();
    await assertSucceeds(getDoc(doc(invitado, 'grupos/g1')));
    await assertFails(getDoc(doc(invitado, 'grupos/g1/privado/enlace')));
    await assertSucceeds(getDoc(doc(como('beto', 'beto@example.test'), 'grupos/g1/privado/enlace')));
    await assertSucceeds(
      getDocs(query(collection(invitado, 'grupos'),
        where('materiaClave', '==', 'calculo'), where('periodo', '==', '2026-2'),
        where('oculto', '==', false))),
    );
  });

  test('de un grupo oculto, el enlace solo lo ven el autor y el admin', async () => {
    await sembrar({ oculto: true, reportantes: ['a', 'b', 'c'] });
    await assertFails(getDoc(doc(como('beto', 'beto@example.test'), 'grupos/g1')));
    await assertFails(getDoc(doc(como('beto', 'beto@example.test'), 'grupos/g1/privado/enlace')));
    await assertSucceeds(getDoc(doc(como('ana', 'ana@example.test'), 'grupos/g1/privado/enlace')));
    await assertSucceeds(getDoc(doc(como('admin', 'admin@example.test'), 'grupos/g1/privado/enlace')));
  });

  test('el enlace no se puede cambiar después', async () => {
    await sembrar();
    await assertFails(
      setDoc(doc(como('ana', 'ana@example.test'), 'grupos/g1/privado/enlace'), {
        enlace: 'https://chat.whatsapp.com/Otro',
      }),
    );
  });

  test('cada cuenta se une o se sale solo a sí misma', async () => {
    await sembrar();
    const t = doc(como('beto', 'beto@example.test'), 'grupos/g1');
    await assertSucceeds(updateDoc(t, { miembros: arrayUnion('beto') }));
    await assertSucceeds(updateDoc(t, { miembros: arrayRemove('beto') }));
    await assertFails(updateDoc(t, { miembros: arrayUnion('carla') }));
    await assertFails(updateDoc(t, { miembros: arrayRemove('ana') }));
    await assertFails(updateDoc(t, { miembros: arrayUnion('beto'), nombre: 'Otro nombre' }));
  });

  test('reportes y moderación funcionan igual que en los tips', async () => {
    await sembrar({ reportantes: ['carla', 'dani'] });
    const t = doc(como('beto', 'beto@example.test'), 'grupos/g1');
    await assertFails(updateDoc(t, { reportantes: ['carla', 'dani', 'beto'], oculto: false }));
    await assertSucceeds(updateDoc(t, { reportantes: ['carla', 'dani', 'beto'], oculto: true }));

    await assertFails(updateDoc(t, { oculto: false, revisado: true }));
    await assertSucceeds(
      updateDoc(doc(como('admin', 'admin@example.test'), 'grupos/g1'), { oculto: false, revisado: true }),
    );
  });

  test('borran el grupo y su enlace el autor o el admin', async () => {
    await sembrar();
    const borrar = (db) => {
      const lote = writeBatch(db);
      lote.delete(doc(db, 'grupos/g1/privado/enlace'));
      lote.delete(doc(db, 'grupos/g1'));
      return lote.commit();
    };
    await assertFails(borrar(como('beto', 'beto@example.test')));
    await assertSucceeds(borrar(como('ana', 'ana@example.test')));
    await sembrar();
    await assertSucceeds(borrar(como('admin', 'admin@example.test')));
  });
});

describe('guías del tutor', () => {
  test('cualquiera las lee y nadie las escribe desde la app', async () => {
    await entorno.withSecurityRulesDisabled((contexto) =>
      setDoc(doc(contexto.firestore(), 'guias/guia_ets_C718'), { texto: 'Temas', sinTexto: false }),
    );
    const invitado = entorno.unauthenticatedContext().firestore();
    await assertSucceeds(getDoc(doc(invitado, 'guias/guia_ets_C718')));
    await assertFails(setDoc(doc(invitado, 'guias/otra'), { texto: 'x' }));
    await assertFails(
      setDoc(doc(como('admin', 'admin@example.test'), 'guias/guia_ets_C718'), { texto: 'Cambiado' }),
    );
  });
});
