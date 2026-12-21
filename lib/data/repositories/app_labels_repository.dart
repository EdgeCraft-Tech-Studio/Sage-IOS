import 'package:flutter/foundation.dart';
import 'package:sage/core/native/models/app_selection.dart';
import 'package:sage/core/network/api_client.dart';
import 'package:sage/core/network/supabase_config.dart';

/// The app names saved on the server (supabase/step3_app_labels.sql, table user_app_labels).
/// Only the names the user typed and which ones are starred. Never Apple tokens, never usage.
@immutable
class RemoteAppLabels {
  const RemoteAppLabels({required this.labels, required this.starred});

  static const RemoteAppLabels empty =
      RemoteAppLabels(labels: <String>[], starred: <String>[]);

  final List<String> labels;
  final List<String> starred;

  bool get isEmpty => labels.isEmpty;

  /// Builds a valid value: names follow the rules, no duplicates, stars are a subset of the names.
  factory RemoteAppLabels.clean(
      Iterable<Object?> labels, Iterable<Object?> starred) {
    final names = AppLabelRules.cleanList(labels);
    final keys = {for (final n in names) n.toLowerCase()};
    final stars = AppLabelRules.cleanList(
      starred
          .where((s) => s is String && keys.contains(s.trim().toLowerCase())),
      max: AppSelectionLimits.maxStarred,
    );
    return RemoteAppLabels(
        labels: List.unmodifiable(names), starred: List.unmodifiable(stars));
  }

  /// Same names and stars (order matters: it is the order the user sees).
  bool sameAs(RemoteAppLabels other) =>
      listEquals(labels, other.labels) && listEquals(starred, other.starred);
}

abstract class AppLabelsRepository {
  /// The saved names, or [RemoteAppLabels.empty]. Throws [ApiException] when offline or signed out.
  Future<RemoteAppLabels> fetch();

  /// Replaces the saved names (an empty list clears them). Throws [ApiException] on failure.
  Future<void> save(RemoteAppLabels value);
}

class SupabaseAppLabelsRepository implements AppLabelsRepository {
  SupabaseAppLabelsRepository(this._api);
  final ApiClient _api;

  @override
  Future<RemoteAppLabels> fetch() async {
    final j = await _api.post(
        '${SupabaseConfig.restUrl}/rpc/get_my_app_labels', null, true);
    final labels = j['labels'];
    final starred = j['starred'];
    return RemoteAppLabels.clean(
      labels is List ? labels : const <Object?>[],
      starred is List ? starred : const <Object?>[],
    );
  }

  @override
  Future<void> save(RemoteAppLabels value) async {
    final clean = RemoteAppLabels.clean(value.labels, value.starred);
    await _api.post(
        '${SupabaseConfig.restUrl}/rpc/save_my_app_labels',
        <String, dynamic>{'p_labels': clean.labels, 'p_starred': clean.starred},
        true);
  }
}

/// Used off iPhone and in tests. Keeps the value in memory.
class FakeAppLabelsRepository implements AppLabelsRepository {
  FakeAppLabelsRepository([this.value = RemoteAppLabels.empty]);

  RemoteAppLabels value;

  /// Set to make the next calls fail like a network error.
  bool offline = false;
  int saves = 0;

  @override
  Future<RemoteAppLabels> fetch() async {
    if (offline) throw const ApiException('offline', isNetwork: true);
    return value;
  }

  @override
  Future<void> save(RemoteAppLabels v) async {
    if (offline) throw const ApiException('offline', isNetwork: true);
    saves++;
    value = RemoteAppLabels.clean(v.labels, v.starred);
  }
}
