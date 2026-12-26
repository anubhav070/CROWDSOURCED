class UserModel {
  final String id;
  final String name;
  final String email;
  final String role; // 'citizen' | 'officer' | 'admin'
  final int points;
  final String badge;
  final int validReports;
  final int resolvedCount;
  final int verifiedProofs;
  final int sammanPosted;
  final int appreciations;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.role = 'citizen',
    this.points = 0,
    this.badge = 'Civic Starter',
    this.validReports = 0,
    this.resolvedCount = 0,
    this.verifiedProofs = 0,
    this.sammanPosted = 0,
    this.appreciations = 0,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    final role = (map['role'] ?? 'citizen').toString().toLowerCase();
    final points = (map['points'] ?? 0) as int;

    return UserModel(
      id: id,
      name: (map['name'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      role: role,
      points: points,
      badge: (map['badge'] ?? _defaultBadge(role, points)).toString(),
      validReports: (map['valid_reports'] ?? 0) as int,
      resolvedCount: (map['resolved_count'] ?? 0) as int,
      verifiedProofs: (map['verified_proofs'] ?? 0) as int,
      sammanPosted: (map['samman_posted'] ?? 0) as int,
      appreciations: (map['appreciations'] ?? 0) as int,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'role': role,
      'points': points,
      'badge': badge,
      'valid_reports': validReports,
      'resolved_count': resolvedCount,
      'verified_proofs': verifiedProofs,
      'samman_posted': sammanPosted,
      'appreciations': appreciations,
    };
  }

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? role,
    int? points,
    String? badge,
    int? validReports,
    int? resolvedCount,
    int? verifiedProofs,
    int? sammanPosted,
    int? appreciations,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      points: points ?? this.points,
      badge: badge ?? this.badge,
      validReports: validReports ?? this.validReports,
      resolvedCount: resolvedCount ?? this.resolvedCount,
      verifiedProofs: verifiedProofs ?? this.verifiedProofs,
      sammanPosted: sammanPosted ?? this.sammanPosted,
      appreciations: appreciations ?? this.appreciations,
    );
  }

  static String _defaultBadge(String role, int points) {
    if (role == 'officer') {
      if (points >= 200) return 'Field Champion';
      if (points >= 80) return 'Fast Responder';
      return 'Active Officer';
    } else if (role == 'admin') {
      if (points >= 250) return "People's Admin";
      if (points >= 100) return 'Model Ward';
      return 'Coordinator';
    }
    if (points >= 150) return 'City Hero';
    if (points >= 60) return 'Area Guardian';
    return 'Civic Starter';
  }
}
