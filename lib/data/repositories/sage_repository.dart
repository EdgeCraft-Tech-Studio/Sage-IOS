import 'package:sage/core/network/api_client.dart';
import 'package:sage/core/network/supabase_config.dart';
import 'package:sage/data/models/sage_models.dart';

class MentorReply {
  const MentorReply(this.text, this.scope);
  final String text;

  /// 'ok' | 'off_topic' | 'crisis' | 'blocked'
  final String scope;
}

/// A friendly, user-facing failure from the mentor.
class MentorFailure implements Exception {
  const MentorFailure(this.message, this.code);
  final String message, code;
  @override
  String toString() => message;
}

abstract class SageRepository {
  Future<MentorReply> askMentor(String message, {String? focusApp});
  Future<List<ChatMsg>> chatHistory({int limit = 40});
  Future<void> clearChat();

  /// Turning consent off also deletes the saved conversation on the server.
  Future<void> setAiConsent(bool value);

  /// Recomputes "years saved" on the backend. Null = offline, caller uses a local estimate.
  Future<SageAgeResult?> sageAge();
}

class SupabaseSageRepository implements SageRepository {
  SupabaseSageRepository(this._api);
  final ApiClient _api;

  MentorFailure _map(ApiException e) {
    if (e.isNetwork) return MentorFailure(e.message, 'network');
    switch (e.code) {
      case 'consent_required':
        return const MentorFailure(
            'Turn on the AI mentor first to chat with Sage.',
            'consent_required');
      case 'rate_limited':
      case 'daily_limit':
      case 'cooldown':
      case 'maintenance':
        return MentorFailure(e.message, e.code ?? 'server');
    }
    if (e.status == 429) return MentorFailure(e.message, 'rate_limited');
    if (e.status == 400) return MentorFailure(e.message, 'invalid');
    if (e.status == 401 || e.status == 403) {
      return const MentorFailure(
          'Please sign in again to chat with Sage.', 'auth');
    }
    return const MentorFailure(
        'Sage is having trouble right now. Please try again in a moment.',
        'server');
  }

  Future<Map<String, dynamic>> _call(Map<String, dynamic> body) async {
    try {
      return await _api.post(SupabaseConfig.mentorFunction, body, true);
    } on ApiException catch (e) {
      throw _map(e);
    }
  }

  @override
  Future<MentorReply> askMentor(String message, {String? focusApp}) async {
    final j = await _call({
      'action': 'send',
      'message': message,
      if (focusApp != null) 'focus_app': focusApp
    });
    final t = (j['text'] ?? '').toString().trim();
    if (t.isEmpty) {
      throw const MentorFailure(
          'Sage had trouble answering. Please try again.', 'empty');
    }
    return MentorReply(t, (j['scope'] ?? 'ok').toString());
  }

  @override
  Future<List<ChatMsg>> chatHistory({int limit = 40}) async {
    final j = await _call({'action': 'history', 'limit': limit});
    final list = j['messages'];
    if (list is! List) return const [];
    return [
      for (final m in list)
        if (m is Map && (m['content'] ?? '').toString().isNotEmpty)
          ChatMsg(m['role'] == 'user', m['content'].toString()),
    ];
  }

  @override
  Future<void> clearChat() async {
    await _call({'action': 'clear'});
  }

  @override
  Future<void> setAiConsent(bool value) async {
    await _call({'action': 'consent', 'value': value});
  }

  @override
  Future<SageAgeResult?> sageAge() async {
    try {
      final j = await _api.post(
          SupabaseConfig.sageAgeFunction, {'mode': 'user'}, true);
      if (j.containsKey('years_saved') || j.containsKey('ready')) {
        return SageAgeResult.fromJson(j);
      }
    } catch (_) {}
    return null;
  }
}
