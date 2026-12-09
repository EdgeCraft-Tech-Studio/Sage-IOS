import 'package:get/get.dart';
import 'package:sage/data/models/sage_models.dart';
import 'package:sage/data/repositories/sage_repository.dart';
import 'package:sage/features/main/controller/user_controller.dart';

/// One chat session (full-screen mentor, or the chat inside an app pop-up).
/// All answers come from the server; history is saved there.
class MentorController {
  final SageRepository _repo = Get.find<SageRepository>();
  final UserController _user = Get.find<UserController>();

  final msgs = <ChatMsg>[].obs;
  final typing = false.obs;

  /// Messages loaded from the server (shown instantly, without the typing animation).
  int historyCount = 0;
  bool _busy = false;

  void addSage(String text) => msgs.add(ChatMsg(false, text));

  Future<bool> loadHistory() async {
    try {
      final h = await _repo.chatHistory(limit: 40);
      msgs.assignAll(h);
      historyCount = h.length;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// [prompt] is ignored on purpose: the server builds the AI context from the account's saved setup,
  /// and the phone can never inject its own. Only an app name (context['app']) is passed as a topic hint.
  Future<void> send(String text,
      {String? prompt, Map<String, dynamic> context = const {}}) async {
    final q = text.trim();
    if (q.isEmpty || _busy) return;
    if (!_user.aiConsent.value) {
      addSage(
          'To chat with Sage, open Ask Sage on the Today tab and turn on the AI mentor first.');
      return;
    }
    _busy = true;
    msgs.add(ChatMsg(true, q.length > 1000 ? q.substring(0, 1000) : q));
    typing.value = true;
    final app = context['app'];
    try {
      final r = await _repo.askMentor(q, focusApp: app is String ? app : null);
      msgs.add(ChatMsg(false, r.text));
    } on MentorFailure catch (e) {
      msgs.add(ChatMsg(false, e.message));
    } catch (_) {
      msgs.add(const ChatMsg(false, 'Something went wrong. Please try again.'));
    } finally {
      typing.value = false;
      _busy = false;
    }
  }

  Future<bool> setConsent(bool value) async {
    try {
      await _repo.setAiConsent(value);
      _user.aiConsent.value = value;
      if (!value) {
        msgs.clear();
        historyCount = 0;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> clear() async {
    try {
      await _repo.clearChat();
      msgs.clear();
      historyCount = 0;
      return true;
    } catch (_) {
      return false;
    }
  }
}
