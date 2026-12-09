import 'package:sage/core/network/api_client.dart';
import 'package:sage/core/network/supabase_config.dart';
import 'package:sage/data/models/user_profile.dart';

/// The account's saved setup as stored on the server.
class RemoteProfile {
  const RemoteProfile(
      {required this.profile,
      required this.onboarded,
      required this.aiConsent});
  final UserProfile profile;
  final bool onboarded, aiConsent;
}

abstract class ProfileRepository {
  Future<RemoteProfile> fetch();

  /// [complete] = true marks onboarding as finished (stays true forever).
  Future<void> save(UserProfile p, {required bool complete});
}

/// Onboarding answers live in Supabase so they survive logout, new phones and reinstalls.
class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._api);
  final ApiClient _api;

  List<String> _list(dynamic v) =>
      v is List ? v.map((e) => e.toString()).toList() : <String>[];

  @override
  Future<RemoteProfile> fetch() async {
    final j = await _api.post(
        '${SupabaseConfig.restUrl}/rpc/get_my_profile', null, true);
    if (j.isEmpty) {
      // No profile row yet.
      return const RemoteProfile(
          profile: UserProfile(), onboarded: false, aiConsent: false);
    }
    return RemoteProfile(
      profile: UserProfile(
        name: (j['name'] as String?) ?? '',
        age: (j['age'] as num?)?.toInt(),
        avgHours: (j['avg_hours'] as num?)?.toDouble(),
        limitHours: (j['limit_hours'] as num?)?.toDouble() ?? 2,
        puck: (j['puck_name'] as String?) ?? 'Sage',
        workApps: _list(j['work_apps']),
        struggleApps: _list(j['struggle_apps']),
      ),
      onboarded: j['onboarded'] == true,
      aiConsent: j['ai_consent'] == true,
    );
  }

  @override
  Future<void> save(UserProfile p, {required bool complete}) async {
    String clip(String s, int n) => s.length > n ? s.substring(0, n) : s;
    await _api.post(
        '${SupabaseConfig.restUrl}/rpc/save_profile',
        {
          'p_name': clip(p.name.trim(), 100),
          'p_age': p.age,
          'p_avg_hours': p.avgHours,
          'p_limit_hours': p.limitHours,
          'p_puck': clip(p.puck.trim(), 40),
          'p_work_apps': p.workApps,
          'p_struggle_apps': p.struggleApps,
          'p_complete': complete,
        },
        true);
  }
}
