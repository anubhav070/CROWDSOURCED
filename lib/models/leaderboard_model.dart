class LeaderboardModel {
  final String userId;
  final String name;
  final String role; // 'citizen' | 'officer' | 'admin'
  final int rank;
  final int score;
  final int resolvedCount;
  final int appreciations;
  final String badge;

  LeaderboardModel({
    required this.userId,
    required this.name,
    required this.role,
    required this.rank,
    required this.score,
    required this.resolvedCount,
    required this.appreciations,
    required this.badge,
  });

  factory LeaderboardModel.fromMap(
    Map<String, dynamic> map, {
    required String userId,
    required int rank,
  }) {
    final role = (map['role'] ?? 'citizen').toString().toLowerCase();
    final score = (map['points'] ?? map['score'] ?? 0) as int;

    return LeaderboardModel(
      userId: userId,
      name: (map['name'] ?? 'User').toString(),
      role: role,
      rank: rank,
      score: score,
      resolvedCount: (map['resolved_count'] ?? map['resolvedCount'] ?? 0) as int,
      appreciations: (map['appreciations'] ?? 0) as int,
      badge: (map['badge'] ?? _computeBadge(role, score)).toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
      'role': role,
      'rank': rank,
      'score': score,
      'resolvedCount': resolvedCount,
      'appreciations': appreciations,
      'badge': badge,
    };
  }

  static String _computeBadge(String role, int points) {
    if (role == 'citizen') {
      if (points >= 150) return 'City Hero';
      if (points >= 60) return 'Area Guardian';
      return 'Civic Starter';
    } else if (role == 'officer') {
      if (points >= 200) return 'Field Champion';
      if (points >= 80) return 'Fast Responder';
      return 'Active Officer';
    } else {
      if (points >= 250) return "People's Admin";
      if (points >= 100) return 'Model Ward';
      return 'Coordinator';
    }
  }
}
