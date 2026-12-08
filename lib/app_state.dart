import 'package:flutter/foundation.dart';

import 'api.dart';

/// Who is signed in, and the saved-job hearts.
class AppState extends ChangeNotifier {
  AppState(this.api);
  final Api api;

  Me? me;
  bool loading = true;

  /// Browsing without an account (jobs and companies are public).
  bool guest = false;

  Set<String> saved = {};

  bool get inApp => me != null || guest;

  Future<void> start() async {
    await api.load();
    try {
      me = await api.me();
    } catch (_) {
      // Offline: keep the saved session; show sign-in for now.
    }
    loading = false;
    notifyListeners();
    if (me != null) _loadSaved();
  }

  Future<void> _loadSaved() async {
    try {
      saved = await api.savedJobIds();
      notifyListeners();
    } catch (_) {}
  }

  void signedIn(Me m) {
    me = m;
    guest = false;
    notifyListeners();
    _loadSaved();
  }

  /// Tab the app opens on (the sign-in shortcuts pick Jobs or Companies).
  int startTab = 0;

  void browseAsGuest({int tab = 0}) {
    guest = true;
    startTab = tab;
    notifyListeners();
  }

  /// Back to the sign-in screen (from guest mode).
  void leaveGuest() {
    guest = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    await api.signOut();
    me = null;
    guest = false;
    saved = {};
    notifyListeners();
  }

  bool isSaved(String jobId) => saved.contains(jobId);

  /// Turns the heart on or off at once; reverts if the server says no.
  Future<void> toggleSaved(String jobId) async {
    final on = !saved.contains(jobId);
    on ? saved.add(jobId) : saved.remove(jobId);
    notifyListeners();
    try {
      await api.setSaved(jobId, on);
    } catch (_) {
      on ? saved.remove(jobId) : saved.add(jobId);
      notifyListeners();
      rethrow;
    }
  }
}
