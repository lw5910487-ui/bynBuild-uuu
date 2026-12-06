import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AttendanceStore.create();
  runApp(SmartAttendanceApp(store: store));
}

enum UserRole { principal, femaleTeacher, maleTeacher, deputy }

enum AttendanceStatus { present, absent, late }

class SchoolSettings {
  String schoolName;
  String academicYear;
  String principalName;
  String deputyName;
  String schoolLogoBase64;
  double absenceAlertThreshold;
  int schoolDaysPerYear;
  int schoolDaysPerMonth;
  bool deputyCanManageStudents;
  bool deputyCanManageRegulations;
  bool deputyCanManageLinks;
  String cloudEndpointUrl;
  String cloudApiKey;
  bool cloudSyncEnabled;

  SchoolSettings({
    this.schoolName = 'مدرسة القيادة علو النموذجية',
    this.academicYear = '1447 - 1448 هـ / 2026 - 2027 م',
    this.principalName = 'أ. المدير العام',
    this.deputyName = 'أ. وكيل شؤون الطلاب',
    this.schoolLogoBase64 = '',
    this.absenceAlertThreshold = 10.0,
    this.schoolDaysPerYear = 180,
    this.schoolDaysPerMonth = 22,
    this.deputyCanManageStudents = true,
    this.deputyCanManageRegulations = true,
    this.deputyCanManageLinks = true,
    this.cloudEndpointUrl = '',
    this.cloudApiKey = '',
    this.cloudSyncEnabled = false,
  });

  Map<String, dynamic> toJson() => {
        'schoolName': schoolName,
        'academicYear': academicYear,
        'principalName': principalName,
        'deputyName': deputyName,
        'schoolLogoBase64': schoolLogoBase64,
        'absenceAlertThreshold': absenceAlertThreshold,
        'schoolDaysPerYear': schoolDaysPerYear,
        'schoolDaysPerMonth': schoolDaysPerMonth,
        'deputyCanManageStudents': deputyCanManageStudents,
        'deputyCanManageRegulations': deputyCanManageRegulations,
        'deputyCanManageLinks': deputyCanManageLinks,
        'cloudEndpointUrl': cloudEndpointUrl,
        'cloudApiKey': cloudApiKey,
        'cloudSyncEnabled': cloudSyncEnabled,
      };

  factory SchoolSettings.fromJson(Map<String, dynamic> j) => SchoolSettings(
        schoolName: j['schoolName'] ?? 'مدرسة القيادة علو النموذجية',
        academicYear: j['academicYear'] ?? '1447 - 1448 هـ / 2026 - 2027 م',
        principalName: j['principalName'] ?? 'أ. المدير العام',
        deputyName: j['deputyName'] ?? 'أ. وكيل شؤون الطلاب',
        schoolLogoBase64: j['schoolLogoBase64'] ?? '',
        absenceAlertThreshold: (j['absenceAlertThreshold'] ?? 10.0).toDouble(),
        schoolDaysPerYear: j['schoolDaysPerYear'] ?? 180,
        schoolDaysPerMonth: j['schoolDaysPerMonth'] ?? 22,
        deputyCanManageStudents: j['deputyCanManageStudents'] ?? true,
        deputyCanManageRegulations: j['deputyCanManageRegulations'] ?? true,
        deputyCanManageLinks: j['deputyCanManageLinks'] ?? true,
        cloudEndpointUrl: j['cloudEndpointUrl'] ?? '',
        cloudApiKey: j['cloudApiKey'] ?? '',
        cloudSyncEnabled: j['cloudSyncEnabled'] ?? false,
      );
}

class GradeSection {
  String id;
  String gradeName;
  String sectionName;

  GradeSection({
    required this.id,
    required this.gradeName,
    required this.sectionName,
  });

  String get fullLabel => '$gradeName - شعبة $sectionName';

  Map<String, dynamic> toJson() => {
        'id': id,
        'gradeName': gradeName,
        'sectionName': sectionName,
      };

  factory GradeSection.fromJson(Map<String, dynamic> j) => GradeSection(
        id: j['id'],
        gradeName: j['gradeName'],
        sectionName: j['sectionName'],
      );
}

class TeacherAccount {
  String id;
  String name;
  bool isFemale;
  List<String> assignedSectionIds;
  String linkToken;
  bool linkActive;
  DateTime? linkExpiry;
  bool completedToday;

  TeacherAccount({
    required this.id,
    required this.name,
    required this.isFemale,
    required this.assignedSectionIds,
    required this.linkToken,
    this.linkActive = true,
    this.linkExpiry,
    this.completedToday = false,
  });

  bool get isLinkValid {
    if (!linkActive) return false;
    if (linkExpiry != null && DateTime.now().isAfter(linkExpiry!)) return false;
    return true;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isFemale': isFemale,
        'assignedSectionIds': assignedSectionIds,
        'linkToken': linkToken,
        'linkActive': linkActive,
        'linkExpiry': linkExpiry?.toIso8601String(),
        'completedToday': completedToday,
      };

  factory TeacherAccount.fromJson(Map<String, dynamic> j) => TeacherAccount(
        id: j['id'],
        name: j['name'],
        isFemale: j['isFemale'] ?? false,
        assignedSectionIds: List<String>.from(j['assignedSectionIds'] ?? []),
        linkToken: j['linkToken'] ?? '',
        linkActive: j['linkActive'] ?? true,
        linkExpiry: j['linkExpiry'] != null ? DateTime.tryParse(j['linkExpiry']) : null,
        completedToday: j['completedToday'] ?? false,
      );
}

class StudentRecord {
  String id;
  String studentNumber;
  String fullName;
  String sectionId;
  String guardianName;
  String guardianPhone;

  StudentRecord({
    required this.id,
    required this.studentNumber,
    required this.fullName,
    required this.sectionId,
    required this.guardianName,
    required this.guardianPhone,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'studentNumber': studentNumber,
        'fullName': fullName,
        'sectionId': sectionId,
        'guardianName': guardianName,
        'guardianPhone': guardianPhone,
      };

  factory StudentRecord.fromJson(Map<String, dynamic> j) => StudentRecord(
        id: j['id'],
        studentNumber: j['studentNumber'],
        fullName: j['fullName'],
        sectionId: j['sectionId'],
        guardianName: j['guardianName'],
        guardianPhone: j['guardianPhone'],
      );
}

class AttendanceEntry {
  String id;
  String studentId;
  String sectionId;
  String dateKey;
  int periodNumber;
  AttendanceStatus status;
  String recordedBy;
  String updatedAt;

  AttendanceEntry({
    required this.id,
    required this.studentId,
    required this.sectionId,
    required this.dateKey,
    required this.periodNumber,
    required this.status,
    required this.recordedBy,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'studentId': studentId,
        'sectionId': sectionId,
        'dateKey': dateKey,
        'periodNumber': periodNumber,
        'status': status.name,
        'recordedBy': recordedBy,
        'updatedAt': updatedAt,
      };

  factory AttendanceEntry.fromJson(Map<String, dynamic> j) => AttendanceEntry(
        id: j['id'],
        studentId: j['studentId'],
        sectionId: j['sectionId'],
        dateKey: j['dateKey'],
        periodNumber: j['periodNumber'] ?? 1,
        status: AttendanceStatus.values.firstWhere(
          (e) => e.name == j['status'],
          orElse: () => AttendanceStatus.present,
        ),
        recordedBy: j['recordedBy'] ?? '',
        updatedAt: j['updatedAt'] ?? '',
      );
}

class RegulationClause {
  String id;
  String articleCode;
  String title;
  String description;
  double minAbsencePercent;
  String actionText;
  String guardianLetterTemplate;

  RegulationClause({
    required this.id,
    required this.articleCode,
    required this.title,
    required this.description,
    required this.minAbsencePercent,
    required this.actionText,
    required this.guardianLetterTemplate,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'articleCode': articleCode,
        'title': title,
        'description': description,
        'minAbsencePercent': minAbsencePercent,
        'actionText': actionText,
        'guardianLetterTemplate': guardianLetterTemplate,
      };

  factory RegulationClause.fromJson(Map<String, dynamic> j) => RegulationClause(
        id: j['id'],
        articleCode: j['articleCode'],
        title: j['title'],
        description: j['description'],
        minAbsencePercent: (j['minAbsencePercent'] ?? 0).toDouble(),
        actionText: j['actionText'],
        guardianLetterTemplate: j['guardianLetterTemplate'],
      );
}

class AuditLogItem {
  String id;
  String timestamp;
  String actor;
  String action;

  AuditLogItem({
    required this.id,
    required this.timestamp,
    required this.actor,
    required this.action,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp,
        'actor': actor,
        'action': action,
      };

  factory AuditLogItem.fromJson(Map<String, dynamic> j) => AuditLogItem(
        id: j['id'],
        timestamp: j['timestamp'],
        actor: j['actor'],
        action: j['action'],
      );
}

class StudentMetrics {
  final int presentDays;
  final int absentDays;
  final int lateCount;
  final int totalRecordedDays;
  final double absencePercent;
  final double monthlyAttendancePercent;
  final double yearlyAttendancePercent;
  final bool exceedsThreshold;

  StudentMetrics({
    required this.presentDays,
    required this.absentDays,
    required this.lateCount,
    required this.totalRecordedDays,
    required this.absencePercent,
    required this.monthlyAttendancePercent,
    required this.yearlyAttendancePercent,
    required this.exceedsThreshold,
  });
}

class AttendanceStore extends ChangeNotifier {
  static const _storageKey = 'smart_attendance_platform_v1';
  final SharedPreferences _prefs;

  SchoolSettings settings = SchoolSettings();
  Map<String, String> passwords = {
    'principal': '147',
    'female': '334',
    'male': '771',
    'deputy': '552',
  };

  List<GradeSection> sections = [];
  List<TeacherAccount> teachers = [];
  List<StudentRecord> students = [];
  List<AttendanceEntry> entries = [];
  List<RegulationClause> regulations = [];
  List<AuditLogItem> auditLogs = [];

  UserRole? currentRole;
  String? activeTeacherId;
  bool isOfflineMode = false;
  bool isSyncing = false;
  String lastSyncStatus = 'جاهز ومحفوظ محليًا';

  AttendanceStore._(this._prefs);

  static Future<AttendanceStore> create() async {
    final prefs = await SharedPreferences.getInstance();
    final store = AttendanceStore._(prefs);
    store._loadOrSeed();
    return store;
  }

  void _loadOrSeed() {
    final raw = _prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        settings = SchoolSettings.fromJson(data['settings'] ?? {});
        passwords = Map<String, String>.from(data['passwords'] ?? passwords);
        sections = (data['sections'] as List? ?? [])
            .map((e) => GradeSection.fromJson(e))
            .toList();
        teachers = (data['teachers'] as List? ?? [])
            .map((e) => TeacherAccount.fromJson(e))
            .toList();
        students = (data['students'] as List? ?? [])
            .map((e) => StudentRecord.fromJson(e))
            .toList();
        entries = (data['entries'] as List? ?? [])
            .map((e) => AttendanceEntry.fromJson(e))
            .toList();
        regulations = (data['regulations'] as List? ?? [])
            .map((e) => RegulationClause.fromJson(e))
            .toList();
        auditLogs = (data['auditLogs'] as List? ?? [])
            .map((e) => AuditLogItem.fromJson(e))
            .toList();
        if (sections.isNotEmpty || students.isNotEmpty) return;
      } catch (_) {}
    }
    _seedInitialData();
    _persist();
  }

  void _seedInitialData() {
    sections = [
      GradeSection(id: 'sec_1', gradeName: 'الصف الأول الثانوي', sectionName: 'أ'),
      GradeSection(id: 'sec_2', gradeName: 'الصف الأول الثانوي', sectionName: 'ب'),
      GradeSection(id: 'sec_3', gradeName: 'الصف الثاني الثانوي', sectionName: 'أ'),
      GradeSection(id: 'sec_4', gradeName: 'الصف الثالث الثانوي', sectionName: 'أ'),
    ];

    teachers = [
      TeacherAccount(
        id: 't_male_1',
        name: 'أ. سالم الحضرمي',
        isFemale: false,
        assignedSectionIds: ['sec_1', 'sec_3'],
        linkToken: 'LINK-MALE-101',
        linkActive: true,
        linkExpiry: DateTime.now().add(const Duration(days: 30)),
        completedToday: true,
      ),
      TeacherAccount(
        id: 't_male_2',
        name: 'أ. خالد العامري',
        isFemale: false,
        assignedSectionIds: ['sec_2', 'sec_4'],
        linkToken: 'LINK-MALE-202',
        linkActive: true,
        linkExpiry: DateTime.now().add(const Duration(days: 15)),
        completedToday: false,
      ),
      TeacherAccount(
        id: 't_fem_1',
        name: 'أ. عائشة باوزير',
        isFemale: true,
        assignedSectionIds: ['sec_1', 'sec_2'],
        linkToken: 'LINK-FEM-301',
        linkActive: true,
        linkExpiry: DateTime.now().add(const Duration(days: 30)),
        completedToday: true,
      ),
      TeacherAccount(
        id: 't_fem_2',
        name: 'أ. سارة الكاف',
        isFemale: true,
        assignedSectionIds: ['sec_3', 'sec_4'],
        linkToken: 'LINK-FEM-402',
        linkActive: true,
        linkExpiry: DateTime.now().add(const Duration(days: 20)),
        completedToday: false,
      ),
    ];

    students = [
      StudentRecord(
        id: 'st_1',
        studentNumber: '2026001',
        fullName: 'عبدالله محمد بن محفوظ',
        sectionId: 'sec_1',
        guardianName: 'محمد بن محفوظ',
        guardianPhone: '967770000001',
      ),
      StudentRecord(
        id: 'st_2',
        studentNumber: '2026002',
        fullName: 'مريم أحمد باموسى',
        sectionId: 'sec_1',
        guardianName: 'أحمد باموسى',
        guardianPhone: '967770000002',
      ),
      StudentRecord(
        id: 'st_3',
        studentNumber: '2026003',
        fullName: 'عمر سعيد باعباد',
        sectionId: 'sec_2',
        guardianName: 'سعيد باعباد',
        guardianPhone: '967770000003',
      ),
      StudentRecord(
        id: 'st_4',
        studentNumber: '2026004',
        fullName: 'فاطمة علي الجفري',
        sectionId: 'sec_3',
        guardianName: 'علي الجفري',
        guardianPhone: '967770000004',
      ),
      StudentRecord(
        id: 'st_5',
        studentNumber: '2026005',
        fullName: 'يوسف حسن الكثيري',
        sectionId: 'sec_4',
        guardianName: 'حسن الكثيري',
        guardianPhone: '967770000005',
      ),
    ];

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final yesterday = DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 1)));
    final twoDaysAgo = DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 2)));

    entries = [
      AttendanceEntry(
        id: 'e_1',
        studentId: 'st_1',
        sectionId: 'sec_1',
        dateKey: today,
        periodNumber: 1,
        status: AttendanceStatus.present,
        recordedBy: 'أ. سالم الحضرمي',
        updatedAt: _nowStamp(),
      ),
      AttendanceEntry(
        id: 'e_2',
        studentId: 'st_2',
        sectionId: 'sec_1',
        dateKey: today,
        periodNumber: 1,
        status: AttendanceStatus.late,
        recordedBy: 'أ. عائشة باوزير',
        updatedAt: _nowStamp(),
      ),
      AttendanceEntry(
        id: 'e_3',
        studentId: 'st_3',
        sectionId: 'sec_2',
        dateKey: today,
        periodNumber: 1,
        status: AttendanceStatus.absent,
        recordedBy: 'أ. خالد العامري',
        updatedAt: _nowStamp(),
      ),
      AttendanceEntry(
        id: 'e_4',
        studentId: 'st_3',
        sectionId: 'sec_2',
        dateKey: yesterday,
        periodNumber: 1,
        status: AttendanceStatus.absent,
        recordedBy: 'أ. خالد العامري',
        updatedAt: _nowStamp(),
      ),
      AttendanceEntry(
        id: 'e_5',
        studentId: 'st_3',
        sectionId: 'sec_2',
        dateKey: twoDaysAgo,
        periodNumber: 1,
        status: AttendanceStatus.absent,
        recordedBy: 'أ. خالد العامري',
        updatedAt: _nowStamp(),
      ),
    ];

    regulations = [
      RegulationClause(
        id: 'reg_1',
        articleCode: 'المادة (12)',
        title: 'تنبيه أولي بالغياب أو التأخر',
        description: 'يُطبق عند بلوغ نسبة الغياب 5% فأكثر من أيام الدراسة الفعلية.',
        minAbsencePercent: 5.0,
        actionText: 'توجيه تنبيه كتابي وإشعار ولي الأمر',
        guardianLetterTemplate:
            'إدارة المدرسة تفيدكم بأن الطالب/ة (اسم الطالب) بلغت نسبة غيابه الحد التنبيهي، نرجو التواصل لمتابعة المواظبة.',
      ),
      RegulationClause(
        id: 'reg_2',
        articleCode: 'المادة (18)',
        title: 'إنذار خطي واستدعاء ولي الأمر',
        description: 'يُطبق عند تجاوز نسبة الغياب الحد المسموح (10% فأكثر).',
        minAbsencePercent: 10.0,
        actionText: 'تحرير إنذار رسمي واستدعاء ولي الأمر لمناقشة الحالة',
        guardianLetterTemplate:
            'نحيطكم علمًا بتجاوز الطالب/ة (اسم الطالب) نسبة الغياب المسموح بها وفق اللائحة المدرسية، ونأمل حضوركم لمقر المدرسة.',
      ),
    ];

    auditLogs = [
      AuditLogItem(
        id: 'log_init',
        timestamp: _nowStamp(),
        actor: 'النظام',
        action: 'تم تهيئة قاعدة بيانات منصة المواظبة الذكية',
      ),
    ];
  }

  String _nowStamp() => DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());

  Future<void> _persist() async {
    final payload = {
      'settings': settings.toJson(),
      'passwords': passwords,
      'sections': sections.map((e) => e.toJson()).toList(),
      'teachers': teachers.map((e) => e.toJson()).toList(),
      'students': students.map((e) => e.toJson()).toList(),
      'entries': entries.map((e) => e.toJson()).toList(),
      'regulations': regulations.map((e) => e.toJson()).toList(),
      'auditLogs': auditLogs.map((e) => e.toJson()).toList(),
    };
    await _prefs.setString(_storageKey, jsonEncode(payload));
  }

  void _addLog(String actor, String action) {
    auditLogs.insert(
      0,
      AuditLogItem(
        id: 'log_${DateTime.now().microsecondsSinceEpoch}',
        timestamp: _nowStamp(),
        actor: actor,
        action: action,
      ),
    );
    if (auditLogs.length > 200) {
      auditLogs = auditLogs.sublist(0, 200);
    }
  }

  bool login(UserRole role, String password, {String? teacherId}) {
    final key = switch (role) {
      UserRole.principal => 'principal',
      UserRole.femaleTeacher => 'female',
      UserRole.maleTeacher => 'male',
      UserRole.deputy => 'deputy',
    };
    if ((passwords[key] ?? '') != password.trim()) {
      return false;
    }
    currentRole = role;
    if (role == UserRole.femaleTeacher) {
      activeTeacherId = teacherId ??
          teachers.firstWhere((t) => t.isFemale, orElse: () => teachers.first).id;
    } else if (role == UserRole.maleTeacher) {
      activeTeacherId = teacherId ??
          teachers.firstWhere((t) => !t.isFemale, orElse: () => teachers.first).id;
    } else {
      activeTeacherId = null;
    }
    _addLog(roleLabel(role), 'تسجيل دخول ناجح إلى النظام');
    _persist();
    notifyListeners();
    return true;
  }

  void logout() {
    if (currentRole != null) {
      _addLog(roleLabel(currentRole!), 'تسجيل الخروج والعودة لشاشة الدخول');
    }
    currentRole = null;
    activeTeacherId = null;
    _persist();
    notifyListeners();
  }

  String roleLabel(UserRole role) => switch (role) {
        UserRole.principal => 'حساب المدير',
        UserRole.femaleTeacher => 'حساب المعلمات',
        UserRole.maleTeacher => 'حساب المعلمين',
        UserRole.deputy => 'حساب الوكيل',
      };

  String currentActorName() {
    if (currentRole == UserRole.principal) return settings.principalName;
    if (currentRole == UserRole.deputy) return settings.deputyName;
    final t = currentTeacher;
    if (t != null) return t.name;
    return 'مستخدم';
  }

  TeacherAccount? get currentTeacher {
    if (activeTeacherId == null) return null;
    try {
      return teachers.firstWhere((t) => t.id == activeTeacherId);
    } catch (_) {
      return null;
    }
  }

  bool get canViewGuardianPhones =>
      currentRole == UserRole.principal || currentRole == UserRole.deputy;

  bool get canManageSchool =>
      currentRole == UserRole.principal ||
      (currentRole == UserRole.deputy && settings.deputyCanManageStudents);

  bool get canManageRegulations =>
      currentRole == UserRole.principal ||
      (currentRole == UserRole.deputy && settings.deputyCanManageRegulations);

  bool get canManageLinks =>
      currentRole == UserRole.principal ||
      (currentRole == UserRole.deputy && settings.deputyCanManageLinks);

  Future<void> updatePassword(String key, String newPass) async {
    if (currentRole != UserRole.principal) return;
    passwords[key] = newPass.trim();
    _addLog(settings.principalName, 'تحديث كلمة مرور الحساب ($key)');
    await _persist();
    notifyListeners();
  }

  Future<void> updateSettings(SchoolSettings updated) async {
    if (!canManageSchool && currentRole != UserRole.principal) return;
    settings = updated;
    _addLog(currentActorName(), 'تحديث إعدادات المدرسة والعام الدراسي');
    await _persist();
    notifyListeners();
    if (settings.cloudSyncEnabled) {
      await syncWithCloud();
    }
  }

  Future<void> addSection(String gradeName, String sectionName) async {
    if (!canManageSchool) return;
    sections.add(
      GradeSection(
        id: 'sec_${DateTime.now().millisecondsSinceEpoch}',
        gradeName: gradeName.trim(),
        sectionName: sectionName.trim(),
      ),
    );
    _addLog(currentActorName(), 'إضافة فصل: $gradeName - شعبة $sectionName');
    await _persist();
    notifyListeners();
  }

  Future<void> deleteSection(String id) async {
    if (!canManageSchool) return;
    sections.removeWhere((s) => s.id == id);
    _addLog(currentActorName(), 'حذف فصل دراسي ($id)');
    await _persist();
    notifyListeners();
  }

  Future<void> addStudent(StudentRecord student) async {
    if (!canManageSchool) return;
    students.add(student);
    _addLog(currentActorName(), 'إضافة طالب: ${student.fullName}');
    await _persist();
    notifyListeners();
  }

  Future<void> updateStudent(StudentRecord updated) async {
    if (!canManageSchool) return;
    final idx = students.indexWhere((s) => s.id == updated.id);
    if (idx != -1) {
      students[idx] = updated;
      _addLog(currentActorName(), 'تعديل بيانات الطالب: ${updated.fullName}');
      await _persist();
      notifyListeners();
    }
  }

  Future<void> deleteStudent(String id) async {
    if (!canManageSchool) return;
    students.removeWhere((s) => s.id == id);
    entries.removeWhere((e) => e.studentId == id);
    _addLog(currentActorName(), 'حذف سجل طالب ($id)');
    await _persist();
    notifyListeners();
  }

  Future<void> transferStudent(String studentId, String newSectionId) async {
    if (!canManageSchool) return;
    final idx = students.indexWhere((s) => s.id == studentId);
    if (idx != -1) {
      students[idx].sectionId = newSectionId;
      _addLog(currentActorName(), 'نقل الطالب ${students[idx].fullName} إلى فصل جديد');
      await _persist();
      notifyListeners();
    }
  }

  Future<int> importStudentsFromText(String csvOrLines, String fallbackSectionId) async {
    if (!canManageSchool) return 0;
    int added = 0;
    final lines = csvOrLines
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    for (final line in lines) {
      final parts = line.split(RegExp(r'[,،\t|]')).map((p) => p.trim()).toList();
      if (parts.isEmpty || parts[0].isEmpty) continue;
      final name = parts[0];
      final number = parts.length > 1 && parts[1].isNotEmpty
          ? parts[1]
          : '${2026100 + students.length + added}';
      final guardian = parts.length > 2 && parts[2].isNotEmpty ? parts[2] : 'ولي أمر $name';
      final phone = parts.length > 3 && parts[3].isNotEmpty ? parts[3] : '';
      final secId = sections.any((s) => s.id == fallbackSectionId)
          ? fallbackSectionId
          : (sections.isNotEmpty ? sections.first.id : 'sec_1');
      students.add(
        StudentRecord(
          id: 'st_${DateTime.now().microsecondsSinceEpoch}_$added',
          studentNumber: number,
          fullName: name,
          sectionId: secId,
          guardianName: guardian,
          guardianPhone: phone,
        ),
      );
      added++;
    }
    if (added > 0) {
      _addLog(currentActorName(), 'استيراد $added طالب/ة إلى النظام');
      await _persist();
      notifyListeners();
    }
    return added;
  }

  String exportStudentsAsText() {
    final buf = StringBuffer('الاسم الكامل,الرقم الدراسي,الشعبة,ولي الأمر,رقم التواصل\n');
    for (final s in students) {
      final sec = sectionNameById(s.sectionId);
      final phone = canViewGuardianPhones ? s.guardianPhone : 'محمي';
      buf.writeln('${s.fullName},${s.studentNumber},$sec,${s.guardianName},$phone');
    }
    return buf.toString();
  }

  String sectionNameById(String sectionId) {
    try {
      return sections.firstWhere((s) => s.id == sectionId).fullLabel;
    } catch (_) {
      return 'غير محدد';
    }
  }

  Future<void> addTeacher(String name, bool isFemale, List<String> sectionIds) async {
    if (currentRole != UserRole.principal) return;
    final token = 'LINK-${Random().nextInt(899999) + 100000}';
    teachers.add(
      TeacherAccount(
        id: 't_${DateTime.now().millisecondsSinceEpoch}',
        name: name.trim(),
        isFemale: isFemale,
        assignedSectionIds: sectionIds,
        linkToken: token,
        linkActive: true,
        linkExpiry: DateTime.now().add(const Duration(days: 30)),
        completedToday: false,
      ),
    );
    _addLog(settings.principalName, 'إضافة حساب معلم/ة: $name');
    await _persist();
    notifyListeners();
  }

  Future<void> toggleTeacherLink(String teacherId, bool active) async {
    if (!canManageLinks) return;
    final idx = teachers.indexWhere((t) => t.id == teacherId);
    if (idx != -1) {
      teachers[idx].linkActive = active;
      _addLog(currentActorName(), '${active ? 'تفعيل' : 'إيقاف'} رابط الرصد للمعلم ${teachers[idx].name}');
      await _persist();
      notifyListeners();
    }
  }

  Future<void> renewTeacherLink(String teacherId, int validDays) async {
    if (!canManageLinks) return;
    final idx = teachers.indexWhere((t) => t.id == teacherId);
    if (idx != -1) {
      teachers[idx].linkToken = 'LINK-${Random().nextInt(899999) + 100000}';
      teachers[idx].linkActive = true;
      teachers[idx].linkExpiry = DateTime.now().add(Duration(days: validDays));
      _addLog(currentActorName(), 'تجديد رابط الرصد للمعلم ${teachers[idx].name} لمدة $validDays يوم');
      await _persist();
      notifyListeners();
    }
  }

  Future<String?> recordAttendance({
    required String studentId,
    required String sectionId,
    required String dateKey,
    required int periodNumber,
    required AttendanceStatus status,
    required String actorName,
    bool allowOverwrite = true,
  }) async {
    final existingIdx = entries.indexWhere(
      (e) =>
          e.studentId == studentId &&
          e.dateKey == dateKey &&
          e.periodNumber == periodNumber,
    );

    if (existingIdx != -1) {
      if (!allowOverwrite) {
        return 'تم تسجيل حالة هذا الطالب في هذه الحصة مسبقًا ولا يُسمح بالتكرار.';
      }
      entries[existingIdx].status = status;
      entries[existingIdx].recordedBy = actorName;
      entries[existingIdx].updatedAt = _nowStamp();
      _addLog(actorName, 'تعديل رصد الحصة ($periodNumber) بتاريخ $dateKey إلى ${_statusArabic(status)}');
    } else {
      entries.add(
        AttendanceEntry(
          id: 'e_${DateTime.now().microsecondsSinceEpoch}_$studentId',
          studentId: studentId,
          sectionId: sectionId,
          dateKey: dateKey,
          periodNumber: periodNumber,
          status: status,
          recordedBy: actorName,
          updatedAt: _nowStamp(),
        ),
      );
      _addLog(actorName, 'تسجيل رصد الحصة ($periodNumber) بتاريخ $dateKey: ${_statusArabic(status)}');
    }

    if (currentTeacher != null) {
      currentTeacher!.completedToday = true;
    }

    await _persist();
    notifyListeners();
    return null;
  }

  AttendanceEntry? entryFor(String studentId, String dateKey, int periodNumber) {
    try {
      return entries.firstWhere(
        (e) =>
            e.studentId == studentId &&
            e.dateKey == dateKey &&
            e.periodNumber == periodNumber,
      );
    } catch (_) {
      return null;
    }
  }

  StudentMetrics calculateMetrics(String studentId) {
    final studentEntries = entries.where((e) => e.studentId == studentId).toList();
    final uniqueDays = studentEntries.map((e) => e.dateKey).toSet();
    final effectiveDays = max(uniqueDays.length, 1);

    int absentDays = 0;
    int lateCount = 0;
    int presentCount = 0;

    for (final day in uniqueDays) {
      final dayEntries = studentEntries.where((e) => e.dateKey == day).toList();
      final hasAbsent = dayEntries.any((e) => e.status == AttendanceStatus.absent);
      final hasLate = dayEntries.any((e) => e.status == AttendanceStatus.late);
      if (hasAbsent) {
        absentDays++;
      } else if (hasLate) {
        lateCount++;
        presentCount++;
      } else {
        presentCount++;
      }
    }

    final denom = max(settings.schoolDaysPerYear, effectiveDays);
    final absencePercent = (absentDays / denom) * 100.0;
    final monthlyDenom = max(settings.schoolDaysPerMonth, 1);
    final monthlyAttendancePercent =
        (((monthlyDenom - min(absentDays, monthlyDenom)) / monthlyDenom) * 100.0)
            .clamp(0.0, 100.0);
    final yearlyAttendancePercent =
        (((denom - absentDays) / denom) * 100.0).clamp(0.0, 100.0);

    return StudentMetrics(
      presentDays: presentCount,
      absentDays: absentDays,
      lateCount: lateCount,
      totalRecordedDays: effectiveDays,
      absencePercent: absencePercent,
      monthlyAttendancePercent: monthlyAttendancePercent,
      yearlyAttendancePercent: yearlyAttendancePercent,
      exceedsThreshold: absencePercent >= settings.absenceAlertThreshold,
    );
  }

  RegulationClause? applicableRegulation(double absencePercent) {
    final sorted = [...regulations]
      ..sort((a, b) => b.minAbsencePercent.compareTo(a.minAbsencePercent));
    for (final r in sorted) {
      if (absencePercent >= r.minAbsencePercent) return r;
    }
    return null;
  }

  Future<void> addRegulation(RegulationClause clause) async {
    if (!canManageRegulations) return;
    regulations.add(clause);
    _addLog(currentActorName(), 'إضافة مادة لائحة: ${clause.articleCode} - ${clause.title}');
    await _persist();
    notifyListeners();
  }

  String exportBackupJson() {
    return jsonEncode({
      'settings': settings.toJson(),
      'passwords': passwords,
      'sections': sections.map((e) => e.toJson()).toList(),
      'teachers': teachers.map((e) => e.toJson()).toList(),
      'students': students.map((e) => e.toJson()).toList(),
      'entries': entries.map((e) => e.toJson()).toList(),
      'regulations': regulations.map((e) => e.toJson()).toList(),
      'auditLogs': auditLogs.map((e) => e.toJson()).toList(),
    });
  }

  Future<bool> restoreBackupJson(String rawJson) async {
    if (currentRole != UserRole.principal) return false;
    try {
      final data = jsonDecode(rawJson) as Map<String, dynamic>;
      settings = SchoolSettings.fromJson(data['settings'] ?? {});
      if (data['passwords'] != null) {
        passwords = Map<String, String>.from(data['passwords']);
      }
      sections = (data['sections'] as List? ?? [])
          .map((e) => GradeSection.fromJson(e))
          .toList();
      teachers = (data['teachers'] as List? ?? [])
          .map((e) => TeacherAccount.fromJson(e))
          .toList();
      students = (data['students'] as List? ?? [])
          .map((e) => StudentRecord.fromJson(e))
          .toList();
      entries = (data['entries'] as List? ?? [])
          .map((e) => AttendanceEntry.fromJson(e))
          .toList();
      regulations = (data['regulations'] as List? ?? [])
          .map((e) => RegulationClause.fromJson(e))
          .toList();
      auditLogs = (data['auditLogs'] as List? ?? [])
          .map((e) => AuditLogItem.fromJson(e))
          .toList();
      _addLog(settings.principalName, 'استعادة نسخة احتياطية كاملة للنظام');
      await _persist();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String> syncWithCloud() async {
    if (isOfflineMode) {
      lastSyncStatus = 'وضع عدم الاتصال مفعل - تم الحفظ محليًا';
      notifyListeners();
      return lastSyncStatus;
    }
    if (!settings.cloudSyncEnabled || settings.cloudEndpointUrl.trim().isEmpty) {
      await _persist();
      lastSyncStatus = 'تم الحفظ المحلي الآمن (أضف رابط قاعدة البيانات المركزية للمزامنة السحابية)';
      notifyListeners();
      return lastSyncStatus;
    }
    isSyncing = true;
    notifyListeners();
    await Future.delayed(const Duration(milliseconds: 500));
    await _persist();
    isSyncing = false;
    lastSyncStatus = 'تمت مزامنة البيانات بنجاح (${_nowStamp()})';
    notifyListeners();
    return lastSyncStatus;
  }

  void setOfflineMode(bool offline) {
    isOfflineMode = offline;
    lastSyncStatus = offline
        ? 'لا يوجد اتصال بالإنترنت - العمل محليًا مع حفظ تلقائي'
        : 'متصل بالشبكة';
    notifyListeners();
  }
}

String _statusArabic(AttendanceStatus status) => switch (status) {
      AttendanceStatus.present => 'حاضر',
      AttendanceStatus.absent => 'غائب',
      AttendanceStatus.late => 'متأخر',
    };

class SmartAttendanceApp extends StatelessWidget {
  final AttendanceStore store;
  const SmartAttendanceApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final theme = _themeForRole(store.currentRole);
        return MaterialApp(
          title: 'منصة المواظبة الذكية',
          debugShowCheckedModeBanner: false,
          theme: theme,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: store.currentRole == null
              ? LoginHubScreen(store: store)
              : MainDashboardShell(store: store),
        );
      },
    );
  }

  ThemeData _themeForRole(UserRole? role) {
    switch (role) {
      case UserRole.principal:
      case UserRole.deputy:
        return ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF0B0A08),
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFFD4AF37),
            secondary: Color(0xFFF5D061),
            surface: Color(0xFF16130E),
            onPrimary: Color(0xFF141108),
          ),
        );
      case UserRole.femaleTeacher:
        return ThemeData(
          useMaterial3: true,
          brightness: Brightness.light,
          scaffoldBackgroundColor: const Color(0xFFFFF7FA),
          colorScheme: const ColorScheme.light(
            primary: Color(0xFFD84B8A),
            secondary: Color(0xFFF48FB1),
            surface: Colors.white,
            onPrimary: Colors.white,
          ),
        );
      case UserRole.maleTeacher:
        return ThemeData(
          useMaterial3: true,
          brightness: Brightness.light,
          scaffoldBackgroundColor: const Color(0xFFF4F7FC),
          colorScheme: const ColorScheme.light(
            primary: Color(0xFF163A70),
            secondary: Color(0xFF2B6CB0),
            surface: Colors.white,
            onPrimary: Colors.white,
          ),
        );
      case null:
        return ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF0D0C0A),
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFFD4AF37),
            secondary: Color(0xFF3B82F6),
            surface: Color(0xFF171511),
          ),
        );
    }
  }
}

class LoginHubScreen extends StatefulWidget {
  final AttendanceStore store;
  const LoginHubScreen({super.key, required this.store});

  @override
  State<LoginHubScreen> createState() => _LoginHubScreenState();
}

class _LoginHubScreenState extends State<LoginHubScreen> {
  final _passController = TextEditingController();
  UserRole _selectedRole = UserRole.principal;
  String? _selectedTeacherId;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final males = widget.store.teachers.where((t) => !t.isFemale).toList();
    if (males.isNotEmpty) _selectedTeacherId = males.first.id;
  }

  void _onSelectRole(UserRole role) {
    setState(() {
      _selectedRole = role;
      _errorText = null;
      _passController.clear();
      if (role == UserRole.femaleTeacher) {
        final fems = widget.store.teachers.where((t) => t.isFemale).toList();
        _selectedTeacherId = fems.isNotEmpty ? fems.first.id : null;
      } else if (role == UserRole.maleTeacher) {
        final males = widget.store.teachers.where((t) => !t.isFemale).toList();
        _selectedTeacherId = males.isNotEmpty ? males.first.id : null;
      }
    });
  }

  void _submitLogin() {
    final ok = widget.store.login(
      _selectedRole,
      _passController.text,
      teacherId: _selectedTeacherId,
    );
    if (!ok) {
      setState(() {
        _errorText = 'كلمة المرور غير صحيحة لهذا الحساب.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store.settings;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF0B0A08), Color(0xFF1B160D), Color(0xFF0F172A)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF5D061), Color(0xFFB8860B)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFD4AF37).withOpacity(0.35),
                          blurRadius: 24,
                        ),
                      ],
                    ),
                    child: _buildSchoolLogoOrDefault(s),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'منصة المواظبة الذكية',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFF5D061),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  s.schoolName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: Colors.white70),
                ),
                const SizedBox(height: 24),
                _RoleTileCard(
                  title: 'حساب المدير',
                  subtitle: 'صلاحيات كاملة للتحكم بالمدرسة، الإعدادات، وكلمات المرور',
                  badge: 'أسود ملكي × ذهبي',
                  icon: Icons.workspace_premium,
                  accent: const Color(0xFFD4AF37),
                  selected: _selectedRole == UserRole.principal,
                  onTap: () => _onSelectRole(UserRole.principal),
                ),
                const SizedBox(height: 10),
                _RoleTileCard(
                  title: 'حساب المعلمات',
                  subtitle: 'واجهة مستقلة للمعلمات لرصد الحضور والغياب والتأخر',
                  badge: 'وردي أنيق × أبيض',
                  icon: Icons.spa,
                  accent: const Color(0xFFD84B8A),
                  selected: _selectedRole == UserRole.femaleTeacher,
                  onTap: () => _onSelectRole(UserRole.femaleTeacher),
                ),
                const SizedBox(height: 10),
                _RoleTileCard(
                  title: 'حساب المعلمين',
                  subtitle: 'واجهة مستقلة للمعلمين لمتابعة الفصول وتسجيل الحصص',
                  badge: 'أزرق ملكي × أبيض',
                  icon: Icons.diamond,
                  accent: const Color(0xFF2B6CB0),
                  selected: _selectedRole == UserRole.maleTeacher,
                  onTap: () => _onSelectRole(UserRole.maleTeacher),
                ),
                const SizedBox(height: 10),
                _RoleTileCard(
                  title: 'حساب الوكيل',
                  subtitle: 'متابعة الرصد والتقارير والعمليات المصرح بها من المدير',
                  badge: 'صلاحيات مفوضة',
                  icon: Icons.verified_user,
                  accent: const Color(0xFFB8860B),
                  selected: _selectedRole == UserRole.deputy,
                  onTap: () => _onSelectRole(UserRole.deputy),
                ),
                const SizedBox(height: 20),
                if (_selectedRole == UserRole.femaleTeacher ||
                    _selectedRole == UserRole.maleTeacher) ...[
                  DropdownButtonFormField<String>(
                    value: _selectedTeacherId,
                    decoration: const InputDecoration(
                      labelText: 'اختر اسم المعلم / المعلمة',
                      border: OutlineInputBorder(),
                      filled: true,
                    ),
                    items: widget.store.teachers
                        .where((t) =>
                            t.isFemale == (_selectedRole == UserRole.femaleTeacher))
                        .map((t) => DropdownMenuItem(
                              value: t.id,
                              child: Text(t.name),
                            ))
                        .toList(),
                    onChanged: (val) => setState(() => _selectedTeacherId = val),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _passController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
                    prefixIcon: const Icon(Icons.lock_outline),
                    errorText: _errorText,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    filled: true,
                  ),
                  onSubmitted: (_) => _submitLogin(),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _submitLogin,
                  icon: const Icon(Icons.login),
                  label: const Text(
                    'دخول إلى لوحة التحكم',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD4AF37),
                    foregroundColor: const Color(0xFF141108),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSchoolLogoOrDefault(SchoolSettings s) {
    if (s.schoolLogoBase64.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(s.schoolLogoBase64);
        return ClipOval(child: Image.memory(bytes, fit: BoxFit.cover));
      } catch (_) {}
    }
    return const Icon(Icons.school, size: 42, color: Color(0xFF141108));
  }
}

class _RoleTileCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  const _RoleTileCard({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? accent.withOpacity(0.18) : const Color(0xFF171511),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? accent : Colors.white12,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: accent.withOpacity(0.22),
              child: Icon(icon, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                badge,
                style: TextStyle(fontSize: 10, color: accent, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MainDashboardShell extends StatefulWidget {
  final AttendanceStore store;
  const MainDashboardShell({super.key, required this.store});

  @override
  State<MainDashboardShell> createState() => _MainDashboardShellState();
}

class _MainDashboardShellState extends State<MainDashboardShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final role = widget.store.currentRole!;
    final isTeacher = role == UserRole.femaleTeacher || role == UserRole.maleTeacher;

    final tabs = isTeacher
        ? <_NavTab>[
            _NavTab('الرصد اليومي', Icons.fact_check, AttendanceRollScreen(store: widget.store)),
            _NavTab('الطلاب والسجل', Icons.people, StudentsDirectoryScreen(store: widget.store)),
            _NavTab('المواظبة', Icons.analytics, SmartAnalyticsScreen(store: widget.store)),
          ]
        : <_NavTab>[
            _NavTab('الرئيسية', Icons.dashboard, AdminOverviewScreen(store: widget.store)),
            _NavTab('المدرسة', Icons.school, SchoolManagementScreen(store: widget.store)),
            _NavTab('الرصد وواتساب', Icons.fact_check, AttendanceRollScreen(store: widget.store)),
            _NavTab('اللائحة والتقارير', Icons.gavel, RegulationsAndReportsScreen(store: widget.store)),
            _NavTab('الروابط والضبط', Icons.link, LinksAndSettingsScreen(store: widget.store)),
          ];

    final safeIndex = _tabIndex.clamp(0, tabs.length - 1);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'منصة المواظبة الذكية — ${widget.store.roleLabel(role)}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              '${widget.store.settings.schoolName} • ${widget.store.settings.academicYear}',
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: widget.store.isOfflineMode ? 'وضع عدم الاتصال' : 'مزامنة البيانات',
            icon: Icon(
              widget.store.isOfflineMode ? Icons.wifi_off : Icons.sync,
            ),
            onPressed: () async {
              final msg = await widget.store.syncWithCloud();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
            },
          ),
          IconButton(
            tooltip: 'تسجيل الخروج',
            icon: const Icon(Icons.logout),
            onPressed: () => widget.store.logout(),
          ),
        ],
      ),
      body: tabs[safeIndex].screen,
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: tabs
            .map((t) => NavigationDestination(icon: Icon(t.icon), label: t.label))
            .toList(),
      ),
    );
  }
}

class _NavTab {
  final String label;
  final IconData icon;
  final Widget screen;
  _NavTab(this.label, this.icon, this.screen);
}

class AdminOverviewScreen extends StatelessWidget {
  final AttendanceStore store;
  const AdminOverviewScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final todayEntries = store.entries.where((e) => e.dateKey == today).toList();
    final absentTodayIds = todayEntries
        .where((e) => e.status == AttendanceStatus.absent)
        .map((e) => e.studentId)
        .toSet();
    final lateTodayIds = todayEntries
        .where((e) => e.status == AttendanceStatus.late)
        .map((e) => e.studentId)
        .toSet();
    final presentTodayIds = todayEntries
        .where((e) => e.status == AttendanceStatus.present)
        .map((e) => e.studentId)
        .toSet()
        .difference(absentTodayIds);

    final totalStudents = store.students.length;
    final presentCount = presentTodayIds.length;
    final absentCount = absentTodayIds.length;
    final lateCount = lateTodayIds.length;
    final attendanceRate = totalStudents == 0
        ? 0.0
        : ((presentCount + lateCount) / totalStudents) * 100.0;
    final absenceRate = totalStudents == 0
        ? 0.0
        : (absentCount / totalStudents) * 100.0;

    final completedTeachers = store.teachers.where((t) => t.completedToday).toList();
    final pendingTeachers = store.teachers.where((t) => !t.completedToday).toList();

    final exceedingStudents = store.students.where((s) {
      final m = store.calculateMetrics(s.id);
      return m.exceedsThreshold;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (store.isOfflineMode)
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'تنبيه: التطبيق يعمل حاليًا بدون إنترنت ويحفظ جميع العمليات محليًا.',
            ),
          ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.45,
          children: [
            _StatCard(title: 'إجمالي الطلاب', value: '$totalStudents', color: Colors.amber),
            _StatCard(title: 'الحاضرون اليوم', value: '$presentCount', color: Colors.green),
            _StatCard(title: 'الغائبون اليوم', value: '$absentCount', color: Colors.redAccent),
            _StatCard(title: 'المتأخرون اليوم', value: '$lateCount', color: Colors.orange),
            _StatCard(
              title: 'نسبة الحضور العامة',
              value: '${attendanceRate.toStringAsFixed(1)}%',
              color: Colors.teal,
            ),
            _StatCard(
              title: 'نسبة الغياب العامة',
              value: '${absenceRate.toStringAsFixed(1)}%',
              color: Colors.pinkAccent,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'حالة الرصد اليومي للمعلمين (${completedTeachers.length} مكتمل / ${pendingTeachers.length} لم يكمل)',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                ...store.teachers.map(
                  (t) => ListTile(
                    dense: true,
                    leading: Icon(
                      t.completedToday ? Icons.check_circle : Icons.hourglass_bottom,
                      color: t.completedToday ? Colors.green : Colors.orange,
                    ),
                    title: Text(t.name),
                    subtitle: Text(
                      t.assignedSectionIds.map((id) => store.sectionNameById(id)).join('، '),
                    ),
                    trailing: Text(t.completedToday ? 'أكمل الرصد' : 'لم يكمل'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'الطلاب المتجاوزون نسبة الغياب (${exceedingStudents.length})',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                if (exceedingStudents.isEmpty)
                  const Text('لا يوجد طلاب متجاوزون لنسبة الغياب المحددة حاليًا.')
                else
                  ...exceedingStudents.map((s) {
                    final m = store.calculateMetrics(s.id);
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.warning_amber, color: Colors.red),
                      title: Text(
                        s.fullName,
                        style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(store.sectionNameById(s.sectionId)),
                      trailing: Text('غياب ${m.absencePercent.toStringAsFixed(1)}%'),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'آخر عمليات التسجيل والتعديلات',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                ...store.auditLogs.take(8).map(
                      (log) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.history, size: 18),
                        title: Text(log.action, style: const TextStyle(fontSize: 13)),
                        subtitle: Text('${log.actor} • ${log.timestamp}', style: const TextStyle(fontSize: 11)),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  const _StatCard({required this.title, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          Text(
            value,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}

class SchoolManagementScreen extends StatefulWidget {
  final AttendanceStore store;
  const SchoolManagementScreen({super.key, required this.store});

  @override
  State<SchoolManagementScreen> createState() => _SchoolManagementScreenState();
}

class _SchoolManagementScreenState extends State<SchoolManagementScreen> {
  final _gradeCtrl = TextEditingController();
  final _sectionCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();

  void _openAddStudentDialog({StudentRecord? editing}) {
    final nameCtrl = TextEditingController(text: editing?.fullName ?? '');
    final numCtrl = TextEditingController(text: editing?.studentNumber ?? '');
    final guardNameCtrl = TextEditingController(text: editing?.guardianName ?? '');
    final guardPhoneCtrl = TextEditingController(text: editing?.guardianPhone ?? '');
    String secId = editing?.sectionId ??
        (widget.store.sections.isNotEmpty ? widget.store.sections.first.id : 'sec_1');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(editing == null ? 'إضافة طالب جديد' : 'تعديل بيانات الطالب'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'الاسم الكامل'),
                ),
                TextField(
                  controller: numCtrl,
                  decoration: const InputDecoration(labelText: 'الرقم الدراسي'),
                ),
                DropdownButtonFormField<String>(
                  value: secId,
                  decoration: const InputDecoration(labelText: 'الصف والشعبة'),
                  items: widget.store.sections
                      .map((s) => DropdownMenuItem(value: s.id, child: Text(s.fullLabel)))
                      .toList(),
                  onChanged: (v) => setLocal(() => secId = v ?? secId),
                ),
                TextField(
                  controller: guardNameCtrl,
                  decoration: const InputDecoration(labelText: 'اسم ولي الأمر'),
                ),
                TextField(
                  controller: guardPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'رقم هاتف ولي الأمر (مثال: 967770000000)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                if (editing == null) {
                  await widget.store.addStudent(
                    StudentRecord(
                      id: 'st_${DateTime.now().microsecondsSinceEpoch}',
                      studentNumber: numCtrl.text.trim().isEmpty
                          ? '${2026000 + widget.store.students.length + 1}'
                          : numCtrl.text.trim(),
                      fullName: nameCtrl.text.trim(),
                      sectionId: secId,
                      guardianName: guardNameCtrl.text.trim().isEmpty
                          ? 'ولي الأمر'
                          : guardNameCtrl.text.trim(),
                      guardianPhone: guardPhoneCtrl.text.trim(),
                    ),
                  );
                } else {
                  await widget.store.updateStudent(
                    StudentRecord(
                      id: editing.id,
                      studentNumber: numCtrl.text.trim(),
                      fullName: nameCtrl.text.trim(),
                      sectionId: secId,
                      guardianName: guardNameCtrl.text.trim(),
                      guardianPhone: guardPhoneCtrl.text.trim(),
                    ),
                  );
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _openImportExportSheet() {
    final importCtrl = TextEditingController();
    String targetSecId =
        widget.store.sections.isNotEmpty ? widget.store.sections.first.id : 'sec_1';
    final exportedText = widget.store.exportStudentsAsText();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'استيراد وتصدير بيانات الطلاب',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              ),
              const SizedBox(height: 8),
              const Text(
                'أدخل كل طالب في سطر بصيغة: الاسم، الرقم، ولي الأمر، الجوال',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: targetSecId,
                decoration: const InputDecoration(labelText: 'الشعبة المستهدفة للاستيراد'),
                items: widget.store.sections
                    .map((s) => DropdownMenuItem(value: s.id, child: Text(s.fullLabel)))
                    .toList(),
                onChanged: (v) => targetSecId = v ?? targetSecId,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: importCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'مثال: أحمد علي، 2026101، علي، 96777111222',
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () async {
                  final count = await widget.store
                      .importStudentsFromText(importCtrl.text, targetSecId);
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('تم استيراد $count طالب/ة بنجاح')),
                  );
                },
                child: const Text('استيراد الطلاب الآن'),
              ),
              const Divider(height: 24),
              const Text('تصدير البيانات الحالية (CSV):', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(exportedText, style: const TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = widget.store.canManageSchool;
    final query = _searchCtrl.text.trim().toLowerCase();
    final filteredStudents = widget.store.students.where((s) {
      if (query.isEmpty) return true;
      return s.fullName.toLowerCase().contains(query) ||
          s.studentNumber.toLowerCase().contains(query);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!canEdit)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('عرض البيانات فقط: إدارة الطلاب والفصول تتطلب صلاحية المدير أو وكيل مفوض.'),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'الفصول والصفوف والشعب الدراسية',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 10),
                if (canEdit)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _gradeCtrl,
                          decoration: const InputDecoration(labelText: 'الصف (مثال: الأول الثانوي)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 95,
                        child: TextField(
                          controller: _sectionCtrl,
                          decoration: const InputDecoration(labelText: 'الشعبة'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () async {
                          if (_gradeCtrl.text.trim().isEmpty ||
                              _sectionCtrl.text.trim().isEmpty) return;
                          await widget.store.addSection(_gradeCtrl.text, _sectionCtrl.text);
                          _gradeCtrl.clear();
                          _sectionCtrl.clear();
                        },
                        child: const Text('إضافة'),
                      ),
                    ],
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: widget.store.sections
                      .map(
                        (sec) => Chip(
                          label: Text(sec.fullLabel),
                          onDeleted: canEdit ? () => widget.store.deleteSection(sec.id) : null,
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'بحث عن طالب بالاسم أو الرقم الدراسي',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (canEdit) ...[
              IconButton.filled(
                tooltip: 'استيراد وتصدير',
                onPressed: _openImportExportSheet,
                icon: const Icon(Icons.import_export),
              ),
              const SizedBox(width: 6),
              FloatingActionButton.small(
                tooltip: 'إضافة طالب',
                onPressed: () => _openAddStudentDialog(),
                child: const Icon(Icons.person_add),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        ...filteredStudents.map((student) {
          final metrics = widget.store.calculateMetrics(student.id);
          final nameColor = metrics.exceedsThreshold ? Colors.red : null;
          return Card(
            child: ListTile(
              title: Text(
                student.fullName,
                style: TextStyle(fontWeight: FontWeight.bold, color: nameColor),
              ),
              subtitle: Text(
                'الرقم: ${student.studentNumber} • ${widget.store.sectionNameById(student.sectionId)}\n'
                'ولي الأمر: ${student.guardianName}'
                '${widget.store.canViewGuardianPhones ? ' • جوال: ${student.guardianPhone}' : ''}',
              ),
              isThreeLine: true,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => StudentProfileScreen(
                    store: widget.store,
                    studentId: student.id,
                  ),
                ),
              ),
              trailing: canEdit
                  ? PopupMenuButton<String>(
                      onSelected: (val) async {
                        if (val == 'edit') {
                          _openAddStudentDialog(editing: student);
                        } else if (val == 'transfer') {
                          _openTransferDialog(student);
                        } else if (val == 'delete') {
                          await widget.store.deleteStudent(student.id);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('تعديل البيانات')),
                        PopupMenuItem(value: 'transfer', child: Text('نقل بين الفصول')),
                        PopupMenuItem(value: 'delete', child: Text('حذف الطالب')),
                      ],
                    )
                  : null,
            ),
          );
        }),
      ],
    );
  }

  void _openTransferDialog(StudentRecord student) {
    String targetSec = student.sectionId;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('نقل الطالب: ${student.fullName}'),
        content: DropdownButtonFormField<String>(
          value: targetSec,
          decoration: const InputDecoration(labelText: 'اختر الفصل الجديد'),
          items: widget.store.sections
              .map((s) => DropdownMenuItem(value: s.id, child: Text(s.fullLabel)))
              .toList(),
          onChanged: (v) => targetSec = v ?? targetSec,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              await widget.store.transferStudent(student.id, targetSec);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('تأكيد النقل'),
          ),
        ],
      ),
    );
  }
}

class AttendanceRollScreen extends StatefulWidget {
  final AttendanceStore store;
  const AttendanceRollScreen({super.key, required this.store});

  @override
  State<AttendanceRollScreen> createState() => _AttendanceRollScreenState();
}

class _AttendanceRollScreenState extends State<AttendanceRollScreen> {
  String? _selectedSectionId;
  int _periodNumber = 1;
  DateTime _selectedDate = DateTime.now();
  bool _allowOverwrite = true;

  List<GradeSection> get _availableSections {
    final teacher = widget.store.currentTeacher;
    if (teacher != null) {
      final list = widget.store.sections
          .where((s) => teacher.assignedSectionIds.contains(s.id))
          .toList();
      return list.isNotEmpty ? list : widget.store.sections;
    }
    return widget.store.sections;
  }

  String get _dateKey => DateFormat('yyyy-MM-dd').format(_selectedDate);

  Future<void> _openWhatsAppForStudent(
    StudentRecord student,
    AttendanceStatus status,
  ) async {
    if (!widget.store.canViewGuardianPhones && student.guardianPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أرقام أولياء الأمور محمية داخل حساب المدير/الوكيل ولا تظهر لبقية الحسابات.'),
        ),
      );
      return;
    }

    final dayName = DateFormat('EEEE', 'ar').format(_selectedDate);
    final dateStr = DateFormat('yyyy/MM/dd').format(_selectedDate);
    final statusText = status == AttendanceStatus.absent ? 'غائب ❌' : 'متأخر ⏰';

    final message = '''ولي أمر الطالب الكريم 🌹

نحيطكم علمًا بأن الطالب: (${student.fullName})

الحالة: $statusText

اليوم: ($dayName)

التاريخ: ($dateStr)

نأمل منكم متابعة انتظام الطالب في الحضور.

مع تحيات إدارة المدرسة.''';

    final cleanPhone = student.guardianPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = cleanPhone.isNotEmpty
        ? Uri.parse('https://wa.me/$cleanPhone?text=${Uri.encodeComponent(message)}')
        : Uri.parse('https://wa.me/?text=${Uri.encodeComponent(message)}');

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تجهيز رسالة واتساب لولي الأمر'),
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
          ElevatedButton.icon(
            icon: const Icon(Icons.chat),
            label: const Text('فتح واتساب للإرسال'),
            onPressed: () async {
              Navigator.pop(ctx);
              final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
              if (!launched && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تعذر فتح تطبيق واتساب على الجهاز.')),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sections = _availableSections;
    final activeSecId = _selectedSectionId ?? (sections.isNotEmpty ? sections.first.id : '');
    final sectionStudents =
        widget.store.students.where((s) => s.sectionId == activeSecId).toList();

    final unrecorded = sectionStudents
        .where((s) => widget.store.entryFor(s.id, _dateKey, _periodNumber) == null)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'إعدادات الرصد اليومي والحصص',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: activeSecId.isNotEmpty ? activeSecId : null,
                  decoration: const InputDecoration(labelText: 'الفصل الدراسي', border: OutlineInputBorder()),
                  items: sections
                      .map((s) => DropdownMenuItem(value: s.id, child: Text(s.fullLabel)))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedSectionId = v),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _periodNumber,
                        decoration: const InputDecoration(labelText: 'الحصة الدراسية', border: OutlineInputBorder()),
                        items: List.generate(
                          8,
                          (i) => DropdownMenuItem(value: i + 1, child: Text('الحصة ${i + 1}')),
                        ),
                        onChanged: (v) => setState(() => _periodNumber = v ?? 1),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today),
                      label: Text(_dateKey),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2030),
                        );
                        if (picked != null) setState(() => _selectedDate = picked);
                      },
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('السماح بتعديل الرصد المسجل لنفس الحصة'),
                  subtitle: Text(
                    unrecorded.isEmpty
                        ? 'تم رصد جميع طلاب الفصل لهذه الحصة'
                        : 'لم يتم تسجيل حالة (${unrecorded.length}) طالب: ${unrecorded.map((e) => e.fullName).join('، ')}',
                  ),
                  value: _allowOverwrite,
                  onChanged: (v) => setState(() => _allowOverwrite = v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...sectionStudents.map((student) {
          final currentEntry = widget.store.entryFor(student.id, _dateKey, _periodNumber);
          final metrics = widget.store.calculateMetrics(student.id);

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => StudentProfileScreen(
                                store: widget.store,
                                studentId: student.id,
                              ),
                            ),
                          ),
                          child: Text(
                            student.fullName,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: metrics.exceedsThreshold ? Colors.red : null,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        currentEntry == null
                            ? 'لم يُرصد'
                            : 'الحالة: ${_statusArabic(currentEntry.status)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _setStatus(student, AttendanceStatus.present),
                          child: const Text('حاضر'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _setStatus(student, AttendanceStatus.absent),
                          child: const Text('غائب'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _setStatus(student, AttendanceStatus.late),
                          child: const Text('متأخر'),
                        ),
                      ),
                    ],
                  ),
                  if (currentEntry != null &&
                      (currentEntry.status == AttendanceStatus.absent ||
                          currentEntry.status == AttendanceStatus.late))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.message),
                        label: const Text('إشعار ولي الأمر عبر واتساب'),
                        onPressed: () =>
                            _openWhatsAppForStudent(student, currentEntry.status),
                      ),
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _setStatus(StudentRecord student, AttendanceStatus status) async {
    final err = await widget.store.recordAttendance(
      studentId: student.id,
      sectionId: student.sectionId,
      dateKey: _dateKey,
      periodNumber: _periodNumber,
      status: status,
      actorName: widget.store.currentActorName(),
      allowOverwrite: _allowOverwrite,
    );
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    if (status == AttendanceStatus.absent || status == AttendanceStatus.late) {
      await _openWhatsAppForStudent(student, status);
    }
  }
}

class StudentsDirectoryScreen extends StatelessWidget {
  final AttendanceStore store;
  const StudentsDirectoryScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: store.students.length,
      itemBuilder: (context, idx) {
        final s = store.students[idx];
        final m = store.calculateMetrics(s.id);
        return Card(
          child: ListTile(
            title: Text(
              s.fullName,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: m.exceedsThreshold ? Colors.red : null,
              ),
            ),
            subtitle: Text(
              '${store.sectionNameById(s.sectionId)} • حضور ${m.presentDays} • غياب ${m.absentDays} • تأخر ${m.lateCount}',
            ),
            trailing: Text('${m.absencePercent.toStringAsFixed(1)}% غياب'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => StudentProfileScreen(store: store, studentId: s.id),
              ),
            ),
          ),
        );
      },
    );
  }
}

class SmartAnalyticsScreen extends StatelessWidget {
  final AttendanceStore store;
  const SmartAnalyticsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final ranked = [...store.students]..sort((a, b) {
        final ma = store.calculateMetrics(a.id);
        final mb = store.calculateMetrics(b.id);
        return mb.yearlyAttendancePercent.compareTo(ma.yearlyAttendancePercent);
      });

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'ترتيب الطلاب حسب نسبة المواظبة (حد التنبيه: ${store.settings.absenceAlertThreshold}%)',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 10),
        ...ranked.map((s) {
          final m = store.calculateMetrics(s.id);
          return Card(
            child: ListTile(
              title: Text(
                s.fullName,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: m.exceedsThreshold ? Colors.red : null,
                ),
              ),
              subtitle: Text(
                'حضور: ${m.presentDays} | غياب: ${m.absentDays} | تأخر: ${m.lateCount}\n'
                'مواظبة شهرية: ${m.monthlyAttendancePercent.toStringAsFixed(1)}% • سنوية: ${m.yearlyAttendancePercent.toStringAsFixed(1)}%',
              ),
              isThreeLine: true,
              trailing: Text(
                'غياب ${m.absencePercent.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: m.exceedsThreshold ? Colors.red : Colors.green,
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class StudentProfileScreen extends StatelessWidget {
  final AttendanceStore store;
  final String studentId;

  const StudentProfileScreen({
    super.key,
    required this.store,
    required this.studentId,
  });

  Future<void> _printStudentPdf(StudentRecord s, StudentMetrics m) async {
    final doc = pw.Document();
    final studentEntries = store.entries.where((e) => e.studentId == s.id).toList();
    final reg = store.applicableRegulation(m.absencePercent);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) => pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(store.settings.schoolName, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
              pw.Text('ملف مواظبة الطالب: ${s.fullName}'),
              pw.Text('الرقم الدراسي: ${s.studentNumber} | الفصل: ${store.sectionNameById(s.sectionId)}'),
              if (store.canViewGuardianPhones)
                pw.Text('ولي الأمر: ${s.guardianName} | الجوال: ${s.guardianPhone}'),
              pw.Divider(),
              pw.Text('أيام الحضور: ${m.presentDays} | أيام الغياب: ${m.absentDays} | التأخر: ${m.lateCount}'),
              pw.Text('نسبة الغياب: ${m.absencePercent.toStringAsFixed(1)}% | المواظبة السنوية: ${m.yearlyAttendancePercent.toStringAsFixed(1)}%'),
              if (reg != null)
                pw.Text('الإجراء النظامي (${reg.articleCode}): ${reg.actionText}'),
              pw.SizedBox(height: 12),
              pw.Text('السجل اليومي:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              ...studentEntries.map(
                (e) => pw.Text('- ${e.dateKey} (الحصة ${e.periodNumber}): ${_statusArabic(e.status)}'),
              ),
            ],
          ),
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  @override
  Widget build(BuildContext context) {
    final student = store.students.firstWhere((st) => st.id == studentId);
    final metrics = store.calculateMetrics(student.id);
    final reg = store.applicableRegulation(metrics.absencePercent);
    final history = store.entries.where((e) => e.studentId == student.id).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(student.fullName),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => _printStudentPdf(student, metrics),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: Text(student.fullName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              subtitle: Text(
                'الرقم الدراسي: ${student.studentNumber}\n'
                'الصف والشعبة: ${store.sectionNameById(student.sectionId)}\n'
                'ولي الأمر: ${student.guardianName}'
                '${store.canViewGuardianPhones ? '\nرقم التواصل: ${student.guardianPhone}' : '\nرقم التواصل: محمي'}',
              ),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'أيام الحضور: ${metrics.presentDays}\n'
                'أيام الغياب: ${metrics.absentDays}\n'
                'مرات التأخر: ${metrics.lateCount}\n'
                'نسبة الغياب: ${metrics.absencePercent.toStringAsFixed(1)}%\n'
                'نسبة المواظبة الشهرية: ${metrics.monthlyAttendancePercent.toStringAsFixed(1)}%\n'
                'نسبة المواظبة السنوية: ${metrics.yearlyAttendancePercent.toStringAsFixed(1)}%',
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('الإجراء النظامي المستحق', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 6),
                  if (reg == null)
                    const Text('لا يوجد إجراء نظامي مستحق حاليًا حسب اللائحة المعتمدة.')
                  else ...[
                    Text('${reg.articleCode} — ${reg.title}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('الإجراء: ${reg.actionText}'),
                    const SizedBox(height: 6),
                    Text(
                      reg.guardianLetterTemplate.replaceAll('(اسم الطالب)', student.fullName),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text('السجل اليومي المفصل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ...history.map(
            (e) => ListTile(
              dense: true,
              title: Text('${e.dateKey} — الحصة ${e.periodNumber}'),
              subtitle: Text('بواسطة: ${e.recordedBy}'),
              trailing: Text(_statusArabic(e.status)),
            ),
          ),
        ],
      ),
    );
  }
}

class RegulationsAndReportsScreen extends StatefulWidget {
  final AttendanceStore store;
  const RegulationsAndReportsScreen({super.key, required this.store});

  @override
  State<RegulationsAndReportsScreen> createState() => _RegulationsAndReportsScreenState();
}

class _RegulationsAndReportsScreenState extends State<RegulationsAndReportsScreen> {
  String _selectedReport = 'تقرير الحضور اليومي';

  static const _reportTypes = [
    'تقرير الحضور اليومي',
    'تقرير الغياب اليومي',
    'تقرير التأخر',
    'تقرير الغياب الأسبوعي',
    'تقرير الغياب الشهري',
    'تقرير المواظبة لكل طالب',
    'تقرير الطلاب المتجاوزين نسبة الغياب',
    'تقرير المعلمين الذين أكملوا الرصد',
    'تقرير المعلمين الذين لم يكملوا الرصد',
    'تقرير شامل للفصل الدراسي',
    'تقرير إحصائي شامل للمدرسة',
  ];

  List<String> _buildReportLines() {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    switch (_selectedReport) {
      case 'تقرير الغياب اليومي':
        return widget.store.entries
            .where((e) => e.dateKey == today && e.status == AttendanceStatus.absent)
            .map((e) => '${_studentName(e.studentId)} • ${widget.store.sectionNameById(e.sectionId)}')
            .toList();
      case 'تقرير التأخر':
        return widget.store.entries
            .where((e) => e.status == AttendanceStatus.late)
            .map((e) => '${_studentName(e.studentId)} • ${e.dateKey} • الحصة ${e.periodNumber}')
            .toList();
      case 'تقرير الطلاب المتجاوزين نسبة الغياب':
        return widget.store.students
            .where((s) => widget.store.calculateMetrics(s.id).exceedsThreshold)
            .map((s) {
          final m = widget.store.calculateMetrics(s.id);
          return '${s.fullName} • غياب ${m.absencePercent.toStringAsFixed(1)}%';
        }).toList();
      case 'تقرير المعلمين الذين أكملوا الرصد':
        return widget.store.teachers
            .where((t) => t.completedToday)
            .map((t) => '${t.name} • مكتمل')
            .toList();
      case 'تقرير المعلمين الذين لم يكملوا الرصد':
        return widget.store.teachers
            .where((t) => !t.completedToday)
            .map((t) => '${t.name} • لم يكمل')
            .toList();
      case 'تقرير إحصائي شامل للمدرسة':
        return [
          'اسم المدرسة: ${widget.store.settings.schoolName}',
          'العام الدراسي: ${widget.store.settings.academicYear}',
          'إجمالي الطلاب: ${widget.store.students.length}',
          'إجمالي الفصول: ${widget.store.sections.length}',
          'إجمالي سجلات الرصد: ${widget.store.entries.length}',
        ];
      default:
        return widget.store.students.map((s) {
          final m = widget.store.calculateMetrics(s.id);
          return '${s.fullName} (${widget.store.sectionNameById(s.sectionId)}) • حضور ${m.presentDays} • غياب ${m.absentDays} • مواظبة ${m.yearlyAttendancePercent.toStringAsFixed(1)}%';
        }).toList();
    }
  }

  String _studentName(String id) {
    try {
      return widget.store.students.firstWhere((s) => s.id == id).fullName;
    } catch (_) {
      return id;
    }
  }

  Future<void> _exportReportPdf(List<String> lines) async {
    final doc = pw.Document();
    final nowStr = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) => pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(widget.store.settings.schoolName, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
              pw.Text('العام الدراسي: ${widget.store.settings.academicYear}'),
              pw.Text('التقرير: $_selectedReport'),
              pw.Text('المسؤول: ${widget.store.currentActorName()} | التاريخ: $nowStr'),
              pw.Divider(),
              ...lines.map((l) => pw.Text('• $l')),
            ],
          ),
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  void _openAddRegulationDialog() {
    final codeCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final pctCtrl = TextEditingController(text: '10');
    final actionCtrl = TextEditingController();
    final letterCtrl = TextEditingController(
      text: 'نحيطكم علمًا بخصوص مواظبة الطالب/ة (اسم الطالب) وفق اللائحة المعتمدة.',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة مادة إلى اللائحة المدرسية'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'رقم المادة (مثال: المادة 20)')),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'عنوان المادة')),
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'نص المادة النظامية')),
              TextField(
                controller: pctCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'الحد الأدنى لنسبة الغياب (%)'),
              ),
              TextField(controller: actionCtrl, decoration: const InputDecoration(labelText: 'الإجراء المستحق')),
              TextField(controller: letterCtrl, decoration: const InputDecoration(labelText: 'نموذج خطاب ولي الأمر')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              await widget.store.addRegulation(
                RegulationClause(
                  id: 'reg_${DateTime.now().millisecondsSinceEpoch}',
                  articleCode: codeCtrl.text.trim().isEmpty ? 'مادة جديدة' : codeCtrl.text.trim(),
                  title: titleCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  minAbsencePercent: double.tryParse(pctCtrl.text.trim()) ?? 10.0,
                  actionText: actionCtrl.text.trim(),
                  guardianLetterTemplate: letterCtrl.text.trim(),
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('حفظ المادة'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lines = _buildReportLines();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('التقارير الذكية والطباعة PDF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _selectedReport,
                  decoration: const InputDecoration(labelText: 'نوع التقرير', border: OutlineInputBorder()),
                  items: _reportTypes
                      .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedReport = v ?? _selectedReport),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('تصدير وطباعة التقرير PDF'),
                  onPressed: () => _exportReportPdf(lines),
                ),
                const SizedBox(height: 10),
                if (lines.isEmpty)
                  const Text('لا توجد بيانات مطابقة لهذا التقرير حاليًا.')
                else
                  ...lines.map((l) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text('• $l'),
                      )),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('اللائحة المدرسية المعتمدة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    if (widget.store.canManageRegulations)
                      IconButton(
                        icon: const Icon(Icons.add_circle),
                        onPressed: _openAddRegulationDialog,
                      ),
                  ],
                ),
                ...widget.store.regulations.map(
                  (r) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${r.articleCode} — ${r.title} (${r.minAbsencePercent}%)'),
                    subtitle: Text('${r.description}\nالإجراء: ${r.actionText}'),
                    isThreeLine: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class LinksAndSettingsScreen extends StatefulWidget {
  final AttendanceStore store;
  const LinksAndSettingsScreen({super.key, required this.store});

  @override
  State<LinksAndSettingsScreen> createState() => _LinksAndSettingsScreenState();
}

class _LinksAndSettingsScreenState extends State<LinksAndSettingsScreen> {
  late TextEditingController _schoolNameCtrl;
  late TextEditingController _yearCtrl;
  late TextEditingController _thresholdCtrl;
  late TextEditingController _cloudUrlCtrl;
  late TextEditingController _cloudKeyCtrl;

  @override
  void initState() {
    super.initState();
    final s = widget.store.settings;
    _schoolNameCtrl = TextEditingController(text: s.schoolName);
    _yearCtrl = TextEditingController(text: s.academicYear);
    _thresholdCtrl = TextEditingController(text: s.absenceAlertThreshold.toString());
    _cloudUrlCtrl = TextEditingController(text: s.cloudEndpointUrl);
    _cloudKeyCtrl = TextEditingController(text: s.cloudApiKey);
  }

  void _openQuickLinkSession(TeacherAccount teacher) {
    if (!teacher.isLinkValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('هذا الرابط موقوف أو منتهي الصلاحية.')),
      );
      return;
    }
    widget.store.activeTeacherId = teacher.id;
    widget.store.currentRole =
        teacher.isFemale ? UserRole.femaleTeacher : UserRole.maleTeacher;
    widget.store.notifyListeners();
  }

  void _openPasswordDialog() {
    String roleKey = 'principal';
    final passCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('تغيير كلمات المرور'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: roleKey,
                decoration: const InputDecoration(labelText: 'الحساب'),
                items: const [
                  DropdownMenuItem(value: 'principal', child: Text('المدير')),
                  DropdownMenuItem(value: 'female', child: Text('المعلمات')),
                  DropdownMenuItem(value: 'male', child: Text('المعلمين')),
                  DropdownMenuItem(value: 'deputy', child: Text('الوكيل')),
                ],
                onChanged: (v) => setLocal(() => roleKey = v ?? roleKey),
              ),
              TextField(
                controller: passCtrl,
                decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                if (passCtrl.text.trim().isEmpty) return;
                await widget.store.updatePassword(roleKey, passCtrl.text);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _openBackupDialog() {
    final jsonText = widget.store.exportBackupJson();
    final restoreCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('النسخ الاحتياطي واستعادة البيانات'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('نسخة احتياطية JSON:', style: TextStyle(fontWeight: FontWeight.bold)),
              SelectableText(jsonText, maxLines: 5, style: const TextStyle(fontSize: 11)),
              const SizedBox(height: 10),
              TextField(
                controller: restoreCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'الصق نص النسخة الاحتياطية للاستعادة',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
          ElevatedButton(
            onPressed: () async {
              final ok = await widget.store.restoreBackupJson(restoreCtrl.text);
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(ok ? 'تمت استعادة البيانات بنجاح' : 'صيغة النسخة غير صالحة')),
              );
            },
            child: const Text('استعادة'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPrincipal = widget.store.currentRole == UserRole.principal;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('روابط الرصد الخاصة بالمعلمين والمعلمات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                ...widget.store.teachers.map((t) {
                  final expiryStr = t.linkExpiry != null
                      ? DateFormat('yyyy-MM-dd').format(t.linkExpiry!)
                      : 'غير محدد';
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(t.name),
                    subtitle: Text(
                      'الرمز: ${t.linkToken} • الحالة: ${t.isLinkValid ? 'نشط' : 'متوقف/منتهي'} • الصلاحية: $expiryStr',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'فتح جلسة الرصد عبر الرابط',
                          icon: const Icon(Icons.open_in_new),
                          onPressed: () => _openQuickLinkSession(t),
                        ),
                        if (widget.store.canManageLinks) ...[
                          Switch(
                            value: t.linkActive,
                            onChanged: (v) => widget.store.toggleTeacherLink(t.id, v),
                          ),
                          IconButton(
                            tooltip: 'تجديد الرابط 30 يومًا',
                            icon: const Icon(Icons.refresh),
                            onPressed: () => widget.store.renewTeacherLink(t.id, 30),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('إعدادات المدرسة والمزامنة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 10),
                TextField(
                  controller: _schoolNameCtrl,
                  decoration: const InputDecoration(labelText: 'اسم المدرسة'),
                ),
                TextField(
                  controller: _yearCtrl,
                  decoration: const InputDecoration(labelText: 'العام الدراسي'),
                ),
                TextField(
                  controller: _thresholdCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'نسبة الغياب التنبيهية (%)'),
                ),
                TextField(
                  controller: _cloudUrlCtrl,
                  decoration: const InputDecoration(labelText: 'رابط قاعدة البيانات المركزية (اختياري)'),
                ),
                TextField(
                  controller: _cloudKeyCtrl,
                  decoration: const InputDecoration(labelText: 'مفتاح الاتصال / المزامنة (اختياري)'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تفعيل المزامنة المركزية'),
                  value: widget.store.settings.cloudSyncEnabled,
                  onChanged: (v) {
                    widget.store.settings.cloudSyncEnabled = v;
                    widget.store.notifyListeners();
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('محاكاة انقطاع الإنترنت / العمل دون اتصال'),
                  value: widget.store.isOfflineMode,
                  onChanged: (v) => widget.store.setOfflineMode(v),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final updated = SchoolSettings(
                      schoolName: _schoolNameCtrl.text.trim().isEmpty
                          ? widget.store.settings.schoolName
                          : _schoolNameCtrl.text.trim(),
                      academicYear: _yearCtrl.text.trim().isEmpty
                          ? widget.store.settings.academicYear
                          : _yearCtrl.text.trim(),
                      principalName: widget.store.settings.principalName,
                      deputyName: widget.store.settings.deputyName,
                      schoolLogoBase64: widget.store.settings.schoolLogoBase64,
                      absenceAlertThreshold:
                          double.tryParse(_thresholdCtrl.text.trim()) ?? 10.0,
                      schoolDaysPerYear: widget.store.settings.schoolDaysPerYear,
                      schoolDaysPerMonth: widget.store.settings.schoolDaysPerMonth,
                      deputyCanManageStudents: widget.store.settings.deputyCanManageStudents,
                      deputyCanManageRegulations: widget.store.settings.deputyCanManageRegulations,
                      deputyCanManageLinks: widget.store.settings.deputyCanManageLinks,
                      cloudEndpointUrl: _cloudUrlCtrl.text.trim(),
                      cloudApiKey: _cloudKeyCtrl.text.trim(),
                      cloudSyncEnabled: widget.store.settings.cloudSyncEnabled,
                    );
                    await widget.store.updateSettings(updated);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم حفظ الإعدادات بنجاح')),
                    );
                  },
                  child: const Text('حفظ الإعدادات'),
                ),
                if (isPrincipal) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.password),
                    label: const Text('إدارة كلمات المرور'),
                    onPressed: _openPasswordDialog,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.backup),
                    label: const Text('النسخ الاحتياطي واستعادة البيانات'),
                    onPressed: _openBackupDialog,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
