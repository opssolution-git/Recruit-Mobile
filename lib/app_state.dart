import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'candidate.dart';
import 'employer/employer_api.dart';
import 'employer/parts.dart' show ApplicantAvatar;
import 'i18n.dart';
import 'live_notifications.dart';
import 'notifications.dart';
import 'push.dart';

/// Who is signed in, and the saved-job hearts.
class AppState extends ChangeNotifier {
  AppState(this.api);
  final Api api;

  Me? me;
  bool loading = true;

  /// Browsing without an account (jobs and companies are public).
  bool guest = false;

  Set<String> saved = {};

  /// The candidate's own profile photo from the server.
  Uint8List? photo;

  /// The Google account photo, kept from the last Google sign-in.
  String? googlePhotoUrl;

  /// How this phone signed in: 'google' or 'email'.
  String? signInMethod;

  static const _methodKey = 'signin_method', _googlePhotoKey = 'google_photo', _meKey = 'me', _locationKey = 'job_location';

  /// The city job lists are narrowed to (null = everywhere). Kept on this phone, for guests too.
  String? jobLocation;

  /// Provinces with live jobs and their districts, loaded once for the area picker.
  Map<String, List<String>>? jobAreas;

  Future<void> setJobLocation(String? place) async {
    if (place == jobLocation) return;
    jobLocation = place;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      place == null ? await p.remove(_locationKey) : await p.setString(_locationKey, place);
    } catch (_) {}
  }

  /// Set when the session ended on the server; the sign-in screen explains it once.
  bool sessionExpired = false;

  // ----- employer side

  static const _companyKey = 'employer_company';

  /// Companies this employer account works for; null until loaded.
  List<EmployerCompany>? companies;
  String? companiesError;

  /// The company on screen.
  EmployerCompany? company;

  /// Goes up after any change to hiring data, so open employer screens reload.
  final employerChanges = ValueNotifier<int>(0);

  bool get isEmployer => me?.isEmployer ?? false;

  Future<void> loadCompanies() async {
    final id = me?.id;
    companiesError = null;
    try {
      final list = await api.myCompanies();
      String? last;
      try {
        last = (await SharedPreferences.getInstance()).getString(_companyKey);
      } catch (_) {}
      if (me?.id != id) return; // signed out meanwhile
      companies = list;
      company = list.where((c) => c.id == (company?.id ?? last)).firstOrNull ?? list.firstOrNull;
    } catch (e) {
      if (me?.id != id) return;
      companiesError = e is ApiException ? e.message : t('Something went wrong. Please try again.');
    }
    notifyListeners();
  }

  Future<void> switchCompany(EmployerCompany c) async {
    if (c.id == company?.id) return;
    company = c;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setString(_companyKey, c.id);
    } catch (_) {}
  }

  /// A guest tapped Save or Apply on this job: reopen it after sign-in ('save' or 'apply').
  ({Job job, String action})? returnTo;

  /// Runs when the session expires, before the sign-in screen opens (main.dart closes open pages).
  VoidCallback? onExpired;

  bool get inApp => me != null || guest;

  Future<void> start() async {
    api.onSessionExpired = _sessionEnded;
    await api.load();
    try {
      final p = await SharedPreferences.getInstance();
      signInMethod = p.getString(_methodKey);
      jobLocation = p.getString(_locationKey);
      googlePhotoUrl = p.getString(_googlePhotoKey);
    } catch (_) {}
    try {
      me = await api.me();
      if (me != null) _remember();
    } catch (_) {
      // Offline: open as the account last seen; the server checks the session on the next request.
      if (api.hasSession) me = await _cachedMe();
    }
    loading = false;
    notifyListeners();
    if (me != null) _afterSignIn();
  }

  Future<void> _loadSaved() async {
    try {
      saved = await api.savedJobIds();
      notifyListeners();
    } catch (_) {}
  }

  void signedIn(Me m, {String method = 'email', String? googlePhoto}) {
    me = m;
    // Saving and applying are for job seekers.
    if (m.isEmployer) returnTo = null;
    guest = false;
    signInMethod = method;
    googlePhotoUrl = method == 'google' ? googlePhoto : null;
    notifyListeners();
    _remember();
    _afterSignIn();
  }

  void _afterSignIn() {
    if (isEmployer) {
      loadCompanies();
      return;
    }
    _loadSaved();
    _loadPhoto();
    refreshProfileDone();
  }

  /// Share of the job seeker profile filled in, 0–1 (as on the Profile tab); null until known.
  double? profileDone;

  Future<void> refreshProfileDone() async {
    if (me == null || isEmployer) return;
    try {
      final p = await api.candidateProfile();
      profileDone = p == null ? 0 : (7 - p.missing) / 7;
      notifyListeners();
    } catch (_) {}
  }

  Future<Me?> _cachedMe() async {
    try {
      final s = (await SharedPreferences.getInstance()).getString(_meKey);
      return s == null ? null : Me.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
    } catch (_) {
      return null;
    }
  }

  Future<void> _remember() async {
    try {
      final p = await SharedPreferences.getInstance();
      me == null ? await p.remove(_meKey) : await p.setString(_meKey, jsonEncode(me!.toJson()));
      signInMethod == null ? await p.remove(_methodKey) : await p.setString(_methodKey, signInMethod!);
      googlePhotoUrl == null ? await p.remove(_googlePhotoKey) : await p.setString(_googlePhotoKey, googlePhotoUrl!);
    } catch (_) {}
  }

  Future<void> _loadPhoto() async {
    try {
      photo = await api.photo();
      notifyListeners();
    } catch (_) {}
  }

  /// Upload a new profile photo (JPG), or remove it with null.
  Future<void> setPhoto(Uint8List? jpg) async {
    photo = await api.setPhoto(jpg);
    notifyListeners();
  }

  /// Tab the app opens on (the sign-in shortcuts pick Jobs or Companies).
  int startTab = 0;

  void browseAsGuest({int tab = 0}) {
    returnTo = null;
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
    // This phone stops getting the account's notifications before the session ends.
    LiveNotifications.instance.stop();
    await Push.instance.unregister(api);
    unreadNotifications.value = 0;
    await api.signOut();
    _clearAccount();
    notifyListeners();
  }

  /// The server ended the session (signed out elsewhere, expired): back to sign-in.
  void _sessionEnded() {
    if (me == null) return;
    LiveNotifications.instance.stop();
    unreadNotifications.value = 0;
    onExpired?.call();
    _clearAccount();
    sessionExpired = true;
    notifyListeners();
  }

  void _clearAccount() {
    ApplicantAvatar.forget();
    profileDone = null;
    companies = null;
    companiesError = null;
    company = null;
    me = null;
    guest = false;
    saved = {};
    photo = null;
    signInMethod = null;
    googlePhotoUrl = null;
    _remember();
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
