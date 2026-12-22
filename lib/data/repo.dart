import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import 'dtr_import.dart';
import 'models.dart';

/// A message safe to show the user as-is.
class AppError implements Exception {
  final String message;
  const AppError(this.message);
  @override
  String toString() => message;
}

/// All Firebase reads and writes for Tkeeping OJT.
///
/// Firestore layout:
///   users/{uid}                 role (admin|intern), status, name, email, programId,
///                               intern: school, course, requiredHours; admin: company, position
///   programs/{id}               name, adminUid, code, startMinutes, endMinutes,
///                               lunchMinutes
///   inviteCodes/{CODE}          programId
///   punches/{uid}_{yyyy-MM-dd}  uid, name, programId, date, timeIn, timeOut
///
/// firestore.rules enforces: only approved interns punch, 2 punches a day,
/// Time Out after Time In, server-clock times, and only the intern and
/// their admin can read the intern's records.
class Repo {
  Repo._();
  static final Repo instance = Repo._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _programs =>
      _db.collection('programs');
  CollectionReference<Map<String, dynamic>> get _codes =>
      _db.collection('inviteCodes');
  CollectionReference<Map<String, dynamic>> get _punches =>
      _db.collection('punches');

  static String todayKey([DateTime? d]) =>
      DateFormat('yyyy-MM-dd').format(d ?? DateTime.now());
  static String normCode(String s) => s.trim().toUpperCase();

  // ---------------------------------------------------------------- Auth

  Stream<User?> authChanges() => _auth.authStateChanges();

  Future<User> _createLogin(String email, String password) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      return cred.user!;
    } on FirebaseAuthException catch (e) {
      throw AppError(_authMessage(e));
    }
  }

  /// Intern sign-up: needs a valid invite code; starts as "pending".
  Future<void> registerIntern({
    required String name,
    required String email,
    required String password,
    required String school,
    required String course,
    required int requiredHours,
    required String inviteCode,
  }) async {
    final user = await _createLogin(email, password);
    try {
      final code = await _codes.doc(normCode(inviteCode)).get();
      if (!code.exists) {
        throw const AppError(
          'That invite code is not valid. Ask your supervisor for the right one.',
        );
      }
      await _users.doc(user.uid).set({
        'role': 'intern',
        'status': 'pending',
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'programId': code.data()!['programId'],
        'school': school.trim(),
        'course': course.trim(),
        'requiredHours': requiredHours,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      await user.delete(); // don't leave a login with no profile
      if (e is AppError) rethrow;
      throw AppError(_saveMessage(e));
    }
  }

  /// Admin sign-up: creates the OJT program and its invite code.
  Future<void> registerAdmin({
    required String name,
    required String email,
    required String password,
    required String company,
    required String position,
    required int startMinutes,
    required int endMinutes,
  }) async {
    final user = await _createLogin(email, password);
    try {
      final programRef = _programs.doc();
      await _db.runTransaction((tx) async {
        final code = await _freeCode(tx);
        tx.set(programRef, {
          'name': company.trim(),
          'adminUid': user.uid,
          'code': code,
          'startMinutes': startMinutes,
          'endMinutes': endMinutes,
          'lunchMinutes': 60,
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.set(_codes.doc(code), {'programId': programRef.id});
        tx.set(_users.doc(user.uid), {
          'role': 'admin',
          'status': 'approved',
          'name': name.trim(),
          'email': email.trim().toLowerCase(),
          'programId': programRef.id,
          'company': company.trim(),
          'position': position.trim(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      await user.delete();
      if (e is AppError) rethrow;
      throw AppError(_saveMessage(e));
    }
  }

  Future<String> _freeCode(Transaction tx) async {
    final rnd = Random.secure();
    for (var i = 0; i < 8; i++) {
      final c = 'TK-${1000 + rnd.nextInt(9000)}';
      if (!(await tx.get(_codes.doc(c))).exists) return c;
    }
    throw const AppError('Could not make an invite code. Try again.');
  }

  Future<void> login(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AppError(_authMessage(e));
    }
  }

  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim().toLowerCase());
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') return; // don't reveal who is registered
      throw AppError(_authMessage(e));
    }
  }

  Future<void> logout() => _auth.signOut();

  /// Plain-language reason a Firestore save failed, with the code so it can
  /// be looked up.
  String _saveMessage(Object e) {
    if (e is FirebaseException) {
      final why = switch (e.code) {
        'permission-denied' => 'Firebase refused the save. Publish the Tkeeping rules in Firestore → Rules.',
        'not-found' || 'failed-precondition' => 'The Firestore database was not found. Create it in the Firebase console (Standard edition, "(default)" ID).',
        'unavailable' =>
          'Could not reach Firebase. Check your internet connection.',
        _ => 'Could not create your account.',
      };
      return '$why\n[${e.code}]';
    }
    return 'Could not create your account. ($e)';
  }

  String _authMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'That email is already registered.';
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'weak-password':
        return 'Choose a stronger password (at least 8 characters).';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong email or password.';
      case 'too-many-requests':
        return 'Too many tries. Wait a moment and try again.';
      case 'network-request-failed':
        return 'No internet connection.';
      case 'operation-not-allowed':
        return 'Email/Password sign-in is not enabled in Firebase yet.';
      default:
        return e.message ?? 'Something went wrong. Try again.';
    }
  }

  // ---------------------------------------------------------------- Users & program

  Stream<AppUser?> userStream(String uid) => _users
      .doc(uid)
      .snapshots()
      .map((d) => d.exists ? AppUser.fromDoc(d) : null);

  Stream<Program?> program(String id) => _programs
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? Program.fromDoc(d) : null);

  /// Every intern in a program (admin only), any status.
  Stream<List<AppUser>> interns(String programId) => _users
      .where('programId', isEqualTo: programId)
      .where('role', isEqualTo: 'intern')
      .snapshots()
      .map(
        (q) =>
            q.docs.map(AppUser.fromDoc).toList()
              ..sort((a, b) => a.name.compareTo(b.name)),
      );

  /// Largest photo we store (base64 characters). The picker shrinks photos
  /// to about 400 × 400, which is usually 20–60 KB.
  static const maxPhotoChars = 200000;

  /// Saves (or with null, removes) the user's profile photo.
  Future<void> setPhoto(String uid, Uint8List? jpeg) async {
    if (jpeg == null) {
      await _users.doc(uid).update({'photo': FieldValue.delete()});
      return;
    }
    final b64 = base64Encode(jpeg);
    if (b64.length > maxPhotoChars) {
      throw const AppError('That photo is too large. Try another one.');
    }
    try {
      await _users.doc(uid).update({'photo': b64});
    } on FirebaseException catch (e) {
      throw AppError('Could not save your photo. [${e.code}]');
    }
  }

  Future<void> setInternStatus(String uid, bool approve) =>
      _users.doc(uid).update({'status': approve ? 'approved' : 'declined'});

  Future<void> newInviteCode(Program p) => _db.runTransaction((tx) async {
    final code = await _freeCode(tx);
    tx.set(_codes.doc(code), {'programId': p.id});
    if (p.code.isNotEmpty) tx.delete(_codes.doc(p.code));
    tx.update(_programs.doc(p.id), {'code': code});
  });

  Future<void> setCountLunch(Program p, bool count) =>
      _programs.doc(p.id).update({'countLunch': count});

  Future<void> setShift(Program p, {required int start, required int end}) =>
      _programs.doc(p.id).update({'startMinutes': start, 'endMinutes': end});

  // ---------------------------------------------------------------- Punches

  Stream<DayRecord?> todayStream(String uid) => _punches
      .doc('${uid}_${todayKey()}')
      .snapshots()
      .map((d) => d.exists ? DayRecord.fromDoc(d) : null);

  /// First punch of the day creates the record with Time In; the second adds
  /// Time Out. The rules reject a third punch or an out-of-order one.
  Future<void> punch(AppUser me, {required bool timeIn}) async {
    final ref = _punches.doc('${me.uid}_${todayKey()}');
    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (timeIn) {
          if (snap.exists) throw const AppError('You already timed in today.');
          tx.set(ref, {
            'uid': me.uid,
            'name': me.name,
            'programId': me.programId,
            'date': todayKey(),
            'timeIn': PunchMark.writeNow(),
          });
        } else {
          if (!snap.exists) throw const AppError('Time In first.');
          if (snap.data()!['timeOut'] != null) {
            throw const AppError('You already timed out today.');
          }
          tx.update(ref, {'timeOut': PunchMark.writeNow()});
        }
      });
    } on AppError {
      rethrow;
    } on FirebaseException catch (e) {
      throw AppError(
        e.code == 'permission-denied'
            ? 'That punch is not allowed (approved interns only, 2 punches per day). Check that your phone shows the right date.'
            : 'Could not save your punch. Check your connection.',
      );
    }
  }

  /// Admin: saves old DTR days from a file, each marked `imported`. A day
  /// that already has a record is replaced by the imported one. Returns how
  /// many were saved.
  Future<int> importPunches(
    Program p,
    List<ImportItem> items, {
    void Function(int done)? onProgress,
  }) async {
    Map<String, dynamic> mark(DateTime t) => {'at': Timestamp.fromDate(t)};
    var saved = 0, done = 0;
    final failed = <String>[];
    final ready = items.where((i) => i.ok).toList();
    for (var i = 0; i < ready.length; i += 20) {
      await Future.wait([
        for (final it in ready.skip(i).take(20))
          () async {
            try {
              await _punches.doc(it.docId).set({
                'uid': it.intern!.uid,
                'name': it.intern!.name,
                'programId': p.id,
                'date': it.dateKey,
                'timeIn': mark(it.timeIn!),
                if (it.timeOut != null) 'timeOut': mark(it.timeOut!),
                'imported': true,
                'importedBy': p.adminUid,
                'importedAt': FieldValue.serverTimestamp(),
              });
              saved++;
            } on FirebaseException catch (e) {
              failed.add('${it.dateKey}: ${e.code}');
            } finally {
              onProgress?.call(++done);
            }
          }(),
      ]);
    }
    if (failed.isNotEmpty && saved == 0) {
      throw AppError(
        'Nothing was imported (${failed.first}). Check your connection and try again.',
      );
    }
    return saved;
  }

  List<DayRecord> _sorted(QuerySnapshot<Map<String, dynamic>> q) =>
      q.docs.map(DayRecord.fromDoc).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  /// An intern's own records.
  Stream<List<DayRecord>> myRecords(String uid) =>
      _punches.where('uid', isEqualTo: uid).snapshots().map(_sorted);

  /// One intern's records, as their admin.
  Stream<List<DayRecord>> internRecords(String programId, String uid) =>
      _punches
          .where('programId', isEqualTo: programId)
          .where('uid', isEqualTo: uid)
          .snapshots()
          .map(_sorted);

  /// Every punch in a program (admin), for hours totals.
  Stream<List<DayRecord>> programAll(String programId) => _punches
      .where('programId', isEqualTo: programId)
      .limit(5000)
      .snapshots()
      .map(_sorted);

  /// Everyone's punches in a program for one day (admin).
  Stream<List<DayRecord>> programDay(String programId, String date) => _punches
      .where('programId', isEqualTo: programId)
      .where('date', isEqualTo: date)
      .snapshots()
      .map(_sorted);
}
