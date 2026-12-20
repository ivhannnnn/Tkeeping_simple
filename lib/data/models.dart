import 'package:cloud_firestore/cloud_firestore.dart';

enum Role { admin, intern, unknown }

enum Status { pending, approved, declined }

/// A user: Firestore `users/{uid}`. Interns and admins share one shape.
class AppUser {
  final String uid;
  final Role role;
  final Status status; // interns wait for admin approval; admins are approved
  final String name;
  final String email;
  final String? programId;
  // Intern fields
  final String school;
  final String course;
  final int requiredHours;
  // Admin fields
  final String company;
  final String position;
  final DateTime? createdAt;
  final String?
  photo; // small JPEG, base64 (kept in Firestore to stay on the free plan)

  const AppUser({
    required this.uid,
    required this.role,
    required this.status,
    required this.name,
    required this.email,
    required this.programId,
    this.school = '',
    this.course = '',
    this.requiredHours = 0,
    this.company = '',
    this.position = '',
    this.createdAt,
    this.photo,
  });

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return AppUser(
      uid: doc.id,
      role: switch (d['role']) {
        'admin' => Role.admin,
        'intern' => Role.intern,
        _ => Role.unknown,
      },
      status: switch (d['status']) {
        'approved' => Status.approved,
        'declined' => Status.declined,
        _ => Status.pending,
      },
      name: (d['name'] ?? '') as String,
      email: (d['email'] ?? '') as String,
      programId: d['programId'] as String?,
      school: (d['school'] ?? '') as String,
      course: (d['course'] ?? '') as String,
      requiredHours: (d['requiredHours'] as num?)?.toInt() ?? 0,
      company: (d['company'] ?? '') as String,
      position: (d['position'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      photo: d['photo'] as String?,
    );
  }

  bool get isAdmin => role == Role.admin;
  String get firstName => name.trim().split(RegExp(r'\s+')).first;
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final s = parts.take(2).map((w) => w[0].toUpperCase()).join();
    return s.isEmpty ? '?' : s;
  }
}

/// The admin's OJT program: `programs/{id}`. Holds the shift.
class Program {
  final String id;
  final String name; // company / office name
  final String adminUid;
  final String code; // intern invite code
  final int startMinutes; // minutes after midnight, e.g. 8:00 AM = 480
  final int endMinutes;
  final int lunchMinutes;

  const Program({
    required this.id,
    required this.name,
    required this.adminUid,
    required this.code,
    required this.startMinutes,
    required this.endMinutes,
    required this.lunchMinutes,
  });

  factory Program.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Program(
      id: doc.id,
      name: (d['name'] ?? '') as String,
      adminUid: (d['adminUid'] ?? '') as String,
      code: (d['code'] ?? '') as String,
      startMinutes: (d['startMinutes'] as num?)?.toInt() ?? 480,
      endMinutes: (d['endMinutes'] as num?)?.toInt() ?? 1020,
      lunchMinutes: (d['lunchMinutes'] as num?)?.toInt() ?? 60,
    );
  }

  /// Late = Time In after the shift start.
  bool isLate(DateTime timeIn) =>
      timeIn.hour * 60 + timeIn.minute > startMinutes;

  /// Hours rendered for a day: time between punches minus lunch, when the
  /// day is long enough to include lunch (5 hours or more).
  Duration rendered(DayRecord r) {
    final w = r.span;
    if (w == null) return Duration.zero;
    final lunch = w.inMinutes >= 300
        ? Duration(minutes: lunchMinutes)
        : Duration.zero;
    final v = w - lunch;
    return v.isNegative ? Duration.zero : v;
  }
}

/// One punch (Time In or Time Out): only when it happened.
/// This version of Tkeeping does not record location.
class PunchMark {
  final DateTime? at; // set by the server clock

  const PunchMark({this.at});

  factory PunchMark.fromMap(Map<String, dynamic> m) => PunchMark(
    // A punch just written may not have its server time yet.
    at: (m['at'] as Timestamp?)?.toDate() ?? DateTime.now(),
  );

  /// Map for writing; `at` is always the server's time, never the phone's.
  static Map<String, dynamic> writeNow() => {
    'at': FieldValue.serverTimestamp(),
  };
}

/// One intern's record for one day: `punches/{uid}_{yyyy-MM-dd}`.
class DayRecord {
  final String id;
  final String uid;
  final String name;
  final String programId;
  final String date; // yyyy-MM-dd
  final PunchMark? timeIn;
  final PunchMark? timeOut;

  const DayRecord({
    required this.id,
    required this.uid,
    required this.name,
    required this.programId,
    required this.date,
    required this.timeIn,
    required this.timeOut,
  });

  factory DayRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return DayRecord(
      id: doc.id,
      uid: (d['uid'] ?? '') as String,
      name: (d['name'] ?? '') as String,
      programId: (d['programId'] ?? '') as String,
      date: (d['date'] ?? '') as String,
      timeIn: d['timeIn'] is Map
          ? PunchMark.fromMap(Map<String, dynamic>.from(d['timeIn']))
          : null,
      timeOut: d['timeOut'] is Map
          ? PunchMark.fromMap(Map<String, dynamic>.from(d['timeOut']))
          : null,
    );
  }

  /// Time between Time In and Time Out (lunch not removed).
  Duration? get span => (timeIn?.at != null && timeOut?.at != null)
      ? timeOut!.at!.difference(timeIn!.at!)
      : null;
}
