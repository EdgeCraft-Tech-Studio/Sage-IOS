/// Single place for backend settings.
/// The anon / publishable key is designed to live in a client app (Row Level Security protects the data).
/// NEVER put a service-role key here or anywhere else in the app.
class SupabaseConfig {
  SupabaseConfig._();

  static const String url = 'https://ecjsyhikvdrttldfuuya.supabase.co';
  static const String anonKey =
      'sb_publishable_ebaQXRdxcfByLiK3zJOlQQ_-MzlhnRW';

  static const String authUrl = '$url/auth/v1';
  static const String restUrl = '$url/rest/v1';
  static const String functionsUrl = '$url/functions/v1';

  static const String mentorFunction = '$functionsUrl/sage-chat';
  static const String sageAgeFunction = '$functionsUrl/sage-age';

  /// Where email links send the user back into the app. Must also be listed under
  /// Supabase -> Authentication -> URL Configuration -> Redirect URLs.
  static const String authCallback = 'sage://auth-callback';
}
