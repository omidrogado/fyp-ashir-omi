import 'package:flutter/foundation.dart';
import 'auth_repository.dart';

/// Holds authenticated profile and in-progress onboarding draft data.
class AuthController extends ChangeNotifier {
  AuthController(this._repo);

  final AuthRepository _repo;

  UserProfile? _currentUser;
  bool _isLoading = false;
  String? _error;

  // Onboarding draft fields (collected across screens before final account creation)
  String draftName = '';
  String draftUsername = '';
  String draftPhone = '+92 ';
  String draftPassword = '';
  UserRole draftRole = UserRole.deaf;
  String? draftPhotoPath;

  UserProfile? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> restoreSession() async {
    _currentUser = await _repo.loadSavedProfile();
    notifyListeners();
  }

  Future<bool> login({
    required String phone,
    required String password,
  }) async {
    _setBusy(true);
    try {
      _currentUser = await _repo.login(phone: phone, password: password);
      _error = null;
      return true;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<bool> completeRegistration() async {
    _setBusy(true);
    try {
      _currentUser = await _repo.register(
        name: draftName,
        username: draftUsername,
        phone: draftPhone,
        password: draftPassword,
        role: draftRole,
        photoPath: draftPhotoPath,
      );
      _error = null;
      return true;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> updateProfile({
    String? name,
    String? about,
    UserRole? role,
    String? photoPath,
  }) async {
    if (_currentUser == null) return;
    final cleanName = name?.trim();
    final encodedAvatar =
        photoPath != null ? await AuthRepository.encodeAvatarDataUrl(photoPath) : null;
    _currentUser = _currentUser!.copyWith(
      name: (cleanName != null && cleanName.isNotEmpty) ? cleanName : null,
      about: about?.trim(),
      role: role,
      photoPath: encodedAvatar ?? photoPath,
    );
    await _repo.saveLocalProfile(_currentUser!);
    notifyListeners();
    try {
      await _repo.updateRemoteProfile(
        userId: _currentUser!.id,
        name: (cleanName != null && cleanName.isNotEmpty) ? cleanName : null,
        role: role,
        avatarUrl: encodedAvatar,
      );
    } catch (_) {
      // Keep local update if offline; remote sync retries on next edit
    }
  }

  Future<void> logout() async {
    await _repo.logout();
    _currentUser = null;
    notifyListeners();
  }

  void clearError() {
    if (_error != null) {
      _error = null;
      notifyListeners();
    }
  }

  void _setBusy(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
