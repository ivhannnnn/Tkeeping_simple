// Tests for ../firestore.rules, run on a local emulator with made-up data.
// From the project folder:
//   npm ci --prefix rules_test
//   firebase emulators:exec --only firestore --project demo-tkeeping-simple "npm --prefix rules_test test"
import { after, before, beforeEach, describe, test } from 'node:test';
import { readFileSync } from 'node:fs';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  Timestamp, collection, deleteDoc, doc, getDoc, getDocs, query,
  serverTimestamp, setDoc, updateDoc, where, writeBatch,
} from 'firebase/firestore';

let env;
const as = (uid) => env.authenticatedContext(uid).firestore();
const visitor = () => env.unauthenticatedContext().firestore();

// A punch as the app writes it: server time only.
const now = (extra = {}) => ({ at: serverTimestamp(), ...extra });
// A punch read from an old DTR file: a past time.
const past = (iso) => ({ at: Timestamp.fromDate(new Date(iso)) });

// The date in the Philippines (UTC+8), some days from now.
const manilaDay = (days = 0) => new Date(Date.now() + 8 * 3600_000 + days * 86400_000).toISOString().slice(0, 10);
const today = manilaDay();
const intern = (programId, status) => ({
  role: 'intern', status, programId, name: 'Test Intern', email: 'intern@example.test', requiredHours: 486,
});
const admin = (programId) => ({ role: 'admin', status: 'approved', programId, name: 'Test Admin' });
const program = (adminUid, code) => ({ name: 'Office', adminUid, code, startMinutes: 480, endMinutes: 1020 });

// Program p1: admin "boss", interns "ana" and "ben" (approved), "newbie"
// (pending), "gone" (declined). Program p2: admin "other", intern "cara".
// Ana already has a full day saved on 2026-12-01.
const start = {
  'programs/p1': program('boss', 'TK-1111'),
  'programs/p2': program('other', 'TK-2222'),
  'inviteCodes/TK-1111': { programId: 'p1' },
  'users/boss': admin('p1'),
  'users/other': admin('p2'),
  'users/ana': intern('p1', 'approved'),
  'users/ben': intern('p1', 'approved'),
  'users/newbie': intern('p1', 'pending'),
  'users/gone': intern('p1', 'declined'),
  'users/cara': intern('p2', 'approved'),
  'punches/ana_2026-12-01': {
    uid: 'ana', name: 'Test Intern', programId: 'p1', date: '2026-12-01',
    timeIn: past('2026-12-01T08:00:00+08:00'), timeOut: past('2026-12-01T17:00:00+08:00'),
  },
};

const timeIn = (uid, change = {}, date = today) => setDoc(doc(as(uid), `punches/${uid}_${date}`), {
  uid, name: 'Test Intern', programId: 'p1', date, timeIn: now(), ...change,
});
const timeOut = (uid, by = uid) => updateDoc(doc(as(by), `punches/${uid}_${today}`), { timeOut: now() });
const importDay = (by, uid, change = {}, date = '2026-11-03') => setDoc(doc(as(by), `punches/${uid}_${date}`), {
  uid, name: 'Test Intern', programId: 'p1', date,
  timeIn: past(`${date}T08:00:00+08:00`), timeOut: past(`${date}T17:00:00+08:00`),
  imported: true, importedBy: by, importedAt: serverTimestamp(), ...change,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-tkeeping-simple',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const batch = writeBatch(ctx.firestore());
    for (const [path, data] of Object.entries(start)) batch.set(doc(ctx.firestore(), path), data);
    await batch.commit();
  });
});
after(() => env?.cleanup());

describe('visitors who are not logged in', () => {
  test('can read nothing', async () => {
    for (const path of ['users/ana', 'programs/p1', 'inviteCodes/TK-1111', 'punches/ana_2026-12-01']) {
      await assertFails(getDoc(doc(visitor(), path)));
    }
  });
});

describe('signing up', () => {
  test('an intern joins an existing program as pending', async () => {
    await assertSucceeds(setDoc(doc(as('dan'), 'users/dan'), intern('p1', 'pending')));
  });
  test('an intern cannot approve themself or join a missing program', async () => {
    await assertFails(setDoc(doc(as('dan'), 'users/dan'), intern('p1', 'approved')));
    await assertFails(setDoc(doc(as('dan'), 'users/dan'), intern('nope', 'pending')));
  });
  test('nobody can create a profile for someone else', async () => {
    await assertFails(setDoc(doc(as('ana'), 'users/dan'), intern('p1', 'pending')));
  });
  test('an admin signs up together with a new program and invite code', async () => {
    const db = as('eve');
    const batch = writeBatch(db);
    batch.set(doc(db, 'programs/p3'), program('eve', 'TK-3333'));
    batch.set(doc(db, 'inviteCodes/TK-3333'), { programId: 'p3' });
    batch.set(doc(db, 'users/eve'), admin('p3'));
    await assertSucceeds(batch.commit());
  });
  test('nobody can sign up as admin of an existing program', async () => {
    await assertFails(setDoc(doc(as('eve'), 'users/eve'), admin('p1')));
  });
});

describe('profiles', () => {
  test('are visible to their owner and their own admin only', async () => {
    await assertSucceeds(getDoc(doc(as('ana'), 'users/ana')));
    await assertSucceeds(getDoc(doc(as('boss'), 'users/ana')));
    await assertFails(getDoc(doc(as('ben'), 'users/ana')));
    await assertFails(getDoc(doc(as('other'), 'users/ana')));
  });
  test('only the admin of a program can list its interns', async () => {
    const list = (uid) => getDocs(query(collection(as(uid), 'users'),
      where('programId', '==', 'p1'), where('role', '==', 'intern')));
    await assertSucceeds(list('boss'));
    await assertFails(list('other'));
    await assertFails(list('ana'));
  });
  test('an intern can change their name, but not role, status, program or hours', async () => {
    const mine = doc(as('ana'), 'users/ana');
    await assertSucceeds(updateDoc(mine, { name: 'New Name' }));
    for (const change of [{ role: 'admin' }, { programId: 'p2' }, { requiredHours: 1 }]) {
      await assertFails(updateDoc(mine, change));
    }
    await assertFails(updateDoc(doc(as('newbie'), 'users/newbie'), { status: 'approved' }));
  });
  test('a photo over 200,000 characters is refused', async () => {
    const mine = doc(as('ana'), 'users/ana');
    await assertSucceeds(updateDoc(mine, { photo: 'x'.repeat(200000) }));
    await assertFails(updateDoc(mine, { photo: 'x'.repeat(200001) }));
  });
  test('only their own admin can approve or decline an intern', async () => {
    await assertSucceeds(updateDoc(doc(as('boss'), 'users/newbie'), { status: 'approved' }));
    await assertSucceeds(updateDoc(doc(as('boss'), 'users/newbie'), { status: 'declined' }));
    await assertFails(updateDoc(doc(as('other'), 'users/newbie'), { status: 'approved' }));
    await assertFails(updateDoc(doc(as('ana'), 'users/newbie'), { status: 'approved' }));
  });
  test('cannot be deleted', async () => {
    await assertFails(deleteDoc(doc(as('ana'), 'users/ana')));
    await assertFails(deleteDoc(doc(as('boss'), 'users/ana')));
  });
});

describe('programs and invite codes', () => {
  test('only the admin can change a program, and cannot hand it over', async () => {
    await assertSucceeds(updateDoc(doc(as('boss'), 'programs/p1'), { countLunch: true }));
    await assertFails(updateDoc(doc(as('ana'), 'programs/p1'), { countLunch: true }));
    await assertFails(updateDoc(doc(as('other'), 'programs/p1'), { countLunch: true }));
    await assertFails(updateDoc(doc(as('boss'), 'programs/p1'), { adminUid: 'other' }));
  });
  test('a code can be looked up but not listed', async () => {
    await assertSucceeds(getDoc(doc(as('dan'), 'inviteCodes/TK-1111')));
    await assertFails(getDocs(collection(as('dan'), 'inviteCodes')));
  });
  test('only the admin can replace the code', async () => {
    const replace = (uid) => {
      const db = as(uid);
      const batch = writeBatch(db);
      batch.set(doc(db, 'inviteCodes/TK-9999'), { programId: 'p1' });
      batch.delete(doc(db, 'inviteCodes/TK-1111'));
      return batch.commit();
    };
    await assertFails(replace('ana'));
    await assertFails(replace('other'));
    await assertSucceeds(replace('boss'));
  });
});

describe('punches', () => {
  test('an approved intern can time in once and time out once', async () => {
    await assertSucceeds(timeIn('ana'));
    await assertFails(timeIn('ana'));
    await assertSucceeds(timeOut('ana'));
    await assertFails(timeOut('ana'));
  });
  test('time out needs a time in first', async () => {
    await assertFails(timeOut('ana'));
    await assertFails(timeIn('ana', { timeOut: now() }));
  });
  test('pending and declined interns, and admins, cannot time in', async () => {
    for (const uid of ['newbie', 'gone', 'boss']) await assertFails(timeIn(uid));
  });
  test('the time must come from the server', async () => {
    const early = Timestamp.fromDate(new Date(Date.now() - 3600_000));
    await assertFails(timeIn('ana', { timeIn: now({ at: early }) }));
  });
  test('a time in must be saved under today, Philippine time', async () => {
    for (const days of [-30, -1, 1, 30]) await assertFails(timeIn('ana', {}, manilaDay(days)));
    await assertSucceeds(timeIn('ana'));
  });
  test('an earlier day left open cannot be timed out later', async () => {
    const path = `punches/ana_${manilaDay(-1)}`;
    await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), path), {
      uid: 'ana', name: 'Test Intern', programId: 'p1', date: manilaDay(-1),
      timeIn: now({ at: Timestamp.fromMillis(Date.now() - 86400_000) }),
    }));
    await assertFails(updateDoc(doc(as('ana'), path), { timeOut: now() }));
  });
  test('nobody can punch for someone else or in another program', async () => {
    await assertFails(setDoc(doc(as('ben'), `punches/ana_${today}`), {
      uid: 'ana', name: 'Test Intern', programId: 'p1', date: today, timeIn: now(),
    }));
    await assertFails(timeIn('ana', { programId: 'p2' }));
    await assertSucceeds(timeIn('ana'));
    await assertFails(timeOut('ana', 'ben'));
  });
  test('a punch with a location is refused: this version records none', async () => {
    await assertFails(timeIn('ana', { timeIn: now({ lat: 14.5, lng: 121 }) }));
  });
  test('are visible to the intern and their own admin only', async () => {
    const path = 'punches/ana_2026-12-01';
    await assertSucceeds(getDoc(doc(as('ana'), path)));
    await assertSucceeds(getDoc(doc(as('boss'), path)));
    await assertFails(getDoc(doc(as('ben'), path)));
    await assertFails(getDoc(doc(as('other'), path)));
  });
  test('lists work for the intern and the admin, not for others', async () => {
    const list = (uid, field, value) => getDocs(query(collection(as(uid), 'punches'), where(field, '==', value)));
    await assertSucceeds(list('ana', 'uid', 'ana'));
    await assertSucceeds(list('boss', 'programId', 'p1'));
    await assertFails(list('ana', 'programId', 'p1'));
    await assertFails(list('other', 'programId', 'p1'));
  });
  test('an intern cannot edit or delete a saved day', async () => {
    const saved = doc(as('ana'), 'punches/ana_2026-12-01');
    await assertFails(updateDoc(saved, { timeIn: now() }));
    await assertFails(deleteDoc(saved));
    await assertFails(deleteDoc(doc(as('boss'), 'punches/ana_2026-12-01')));
  });
});

describe('importing old DTRs', () => {
  test('an admin can import a day, and replace a saved one', async () => {
    await assertSucceeds(importDay('boss', 'ana'));
    await assertSucceeds(importDay('boss', 'ana', {}, '2026-12-01'));
  });
  test('interns and other admins cannot import', async () => {
    await assertFails(importDay('ana', 'ana'));
    await assertFails(importDay('other', 'ana'));
  });
  test('only for interns of the program', async () => {
    await assertFails(importDay('boss', 'cara'));
    await assertFails(importDay('boss', 'boss'));
  });
  test('times must be in the past, with time out after time in', async () => {
    await assertFails(importDay('boss', 'ana', { timeIn: past('2099-01-01T08:00:00+08:00') }));
    await assertFails(importDay('boss', 'ana', { timeOut: past('2026-11-03T07:00:00+08:00') }));
  });
  test('an intern cannot time out an imported day', async () => {
    await assertSucceeds(setDoc(doc(as('boss'), `punches/ana_${today}`), {
      uid: 'ana', name: 'Test Intern', programId: 'p1', date: today, timeIn: past(new Date(Date.now() - 3600_000).toISOString()),
      imported: true, importedBy: 'boss', importedAt: serverTimestamp(),
    }));
    await assertFails(timeOut('ana'));
  });
});
