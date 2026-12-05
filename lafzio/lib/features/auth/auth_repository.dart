import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_constants.dart';

enum UserRole {
  deaf('deaf', 'Deaf or mute', 'I sign or type'),
  hearing('hearing', 'Hear and speak', 'I talk or type');

  const UserRole(this.value, this.title, this.subtitle);
  final String value;
  final String title;
  final String subtitle;

  static UserRole fromValue(String? raw) =>
      raw == 'hearing' ? UserRole.hearing : UserRole.deaf;
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.username,
    required this.phone,
    required this.role,
    this.photoPath,
  });

  final String id;
  final String name;
  final String username;
  final String phone;
  final UserRole role;
  final String? photoPath;

  UserProfile copyWith({
    String? name,
    String? username,
    String? phone,
    UserRole? role,
    String? photoPath,
  }) {
    return UserProfile(
      id: id,
      name: name ?? this.name,
      username: username ?? this.username,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      photoPath: photoPath ?? this.photoPath,
    );
  }
}

class AuthRepository {
  static const _kUserId = 'auth_user_id';
  static const _kName = 'auth_name';
  static const _kUsername = 'auth_username';
  static const _kPhone = 'auth_phone';
  static const _kRole = 'auth_role';
  static const _kPhoto = 'auth_photo';

  Future<UserProfile?> loadSavedProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_kUserId);
    if (id == null || id.isEmpty) return null;
    return UserProfile(
      id: id,
      name: prefs.getString(_kName) ?? 'User',
      username: prefs.getString(_kUsername) ?? '',
      phone: prefs.getString(_kPhone) ?? '',
      role: UserRole.fromValue(prefs.getString(_kRole)),
      photoPath: prefs.getString(_kPhoto),
    );
  }

  Future<void> saveLocalProfile(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kUserId, profile.id);
    await prefs.setString(_kName, profile.name);
    await prefs.setString(_kUsername, profile.username);
    await prefs.setString(_kPhone, profile.phone);
    await prefs.setString(_kRole, profile.role.value);
    if (profile.photoPath != null) {
      await prefs.setString(_kPhoto, profile.photoPath!);
    } else {
      await prefs.remove(_kPhoto);
    }
  }

  Future<UserProfile> register({
    required String name,
    required String username,
    required String phone,
    required String password,
    required UserRole role,
    String? photoPath,
  }) async {
    final normalizedPhone = phone.trim();
    final normalizedUsername = username.trim().toLowerCase();

    if (AppConstants.isSupabaseConfigured) {
      final client = Supabase.instance.client;
      final res = await client.auth.signUp(
        email: AppConstants.phoneToAuthEmail(normalizedPhone),
        password: password,
        data: {
          'name': name.trim(),
          'username': normalizedUsername,
          'phone': normalizedPhone,
          'role': role.value,
        },
      );
      final uid = res.user?.id;
      if (uid == null) {
        throw Exception('Registration did not return a user ID.');
      }
      await client.from('profiles').upsert({
        'id': uid,
        'name': name.trim(),
        'username': normalizedUsername,
        'phone': normalizedPhone,
        'role': role.value,
      });
      final profile = UserProfile(
        id: uid,
        name: name.trim(),
        username: normalizedUsername,
        phone: normalizedPhone,
        role: role,
        photoPath: photoPath,
      );
      await saveLocalProfile(profile);
      return profile;
    }

    // Local-only fallback when Supabase keys have not been supplied yet.
    final localProfile = UserProfile(
      id: 'local_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      username: normalizedUsername,
      phone: normalizedPhone,
      role: role,
      photoPath: photoPath,
    );
    await saveLocalProfile(localProfile);
    return localProfile;
  }

  Future<UserProfile> login({
    required String phone,
    required String password,
  }) async {
    final normalizedPhone = phone.trim();

    if (AppConstants.isSupabaseConfigured) {
      final client = Supabase.instance.client;
      final res = await client.auth.signInWithPassword(
        email: AppConstants.phoneToAuthEmail(normalizedPhone),
        password: password,
      );
      final uid = res.user?.id;
      if (uid == null) {
        throw Exception('Invalid phone number or password.');
      }
      final row = await client
          .from('profiles')
          .select()
          .eq('id', uid)
          .single();
      final profile = UserProfile(
        id: uid,
        name: row['name'] as String? ?? 'User',
        username: row['username'] as String? ?? '',
        phone: row['phone'] as String? ?? normalizedPhone,
        role: UserRole.fromValue(row['role'] as String?),
      );
      await saveLocalProfile(profile);
      return profile;
    }

    final saved = await loadSavedProfile();
    if (saved != null && saved.phone == normalizedPhone) {
      return saved;
    }
    throw Exception(
      'Supabase is not configured yet. Please register locally or add SUPABASE_URL & SUPABASE_ANON_KEY.',
    );
  }

  Future<void> logout() async {
    if (AppConstants.isSupabaseConfigured) {
      await Supabase.instance.client.auth.signOut();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kUserId);
  }
}
