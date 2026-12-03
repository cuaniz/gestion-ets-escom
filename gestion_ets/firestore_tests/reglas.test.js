// Pruebas de las reglas de seguridad (firestore.rules) con el emulador.
// Ejecutar desde esta carpeta:  npm install  y luego  npm test
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc } from 'firebase/firestore';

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
    await setDoc(doc(db, 'examenes/e1'), { materia: 'Cálculo' });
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
      setDoc(doc(como('admin', 'admin@example.test'), 'avisos/a1'), { a: 1 }),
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
