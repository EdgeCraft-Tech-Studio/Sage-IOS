class UserProfile {
  const UserProfile({
    this.name = '',
    this.age,
    this.avgHours,
    this.limitHours = 2,
    this.perm = false,
    this.puck = 'Sage',
    this.workApps = const [],
    this.struggleApps = const [],
    this.redLight = false,
    this.notif = true,
    this.paid = true,
    this.puckConnected = true,
    this.streak = 12,
  });

  final String name;
  final int? age;
  final double? avgHours;
  final double limitHours;
  final bool perm, redLight, notif, paid, puckConnected;
  final String puck;
  final List<String> workApps, struggleApps;
  final int streak;

  UserProfile copyWith({
    String? name,
    int? age,
    double? avgHours,
    double? limitHours,
    bool? perm,
    String? puck,
    List<String>? workApps,
    List<String>? struggleApps,
    bool? redLight,
    bool? notif,
    bool? paid,
    bool? puckConnected,
    int? streak,
  }) =>
      UserProfile(
        name: name ?? this.name,
        age: age ?? this.age,
        avgHours: avgHours ?? this.avgHours,
        limitHours: limitHours ?? this.limitHours,
        perm: perm ?? this.perm,
        puck: puck ?? this.puck,
        workApps: workApps ?? this.workApps,
        struggleApps: struggleApps ?? this.struggleApps,
        redLight: redLight ?? this.redLight,
        notif: notif ?? this.notif,
        paid: paid ?? this.paid,
        puckConnected: puckConnected ?? this.puckConnected,
        streak: streak ?? this.streak,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'age': age,
        'avgHours': avgHours,
        'limitHours': limitHours,
        'perm': perm,
        'puck': puck,
        'workApps': workApps,
        'struggleApps': struggleApps,
        'redLight': redLight,
        'notif': notif,
        'paid': paid,
        'puckConnected': puckConnected,
        'streak': streak,
      };

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        name: (j['name'] as String?) ?? '',
        age: (j['age'] as num?)?.toInt(),
        avgHours: (j['avgHours'] as num?)?.toDouble(),
        limitHours: (j['limitHours'] as num?)?.toDouble() ?? 2,
        perm: (j['perm'] as bool?) ?? false,
        puck: (j['puck'] as String?) ?? 'Sage',
        workApps: List<String>.from((j['workApps'] as List?) ?? const []),
        struggleApps:
            List<String>.from((j['struggleApps'] as List?) ?? const []),
        redLight: (j['redLight'] as bool?) ?? false,
        notif: (j['notif'] as bool?) ?? true,
        paid: (j['paid'] as bool?) ?? true,
        puckConnected: (j['puckConnected'] as bool?) ?? true,
        streak: (j['streak'] as num?)?.toInt() ?? 12,
      );
}

/// What is persisted locally between launches.
class PersistedState {
  const PersistedState(
      {required this.user, required this.onboarded, required this.themeKey});
  final UserProfile user;
  final bool onboarded;
  final String themeKey;
}
