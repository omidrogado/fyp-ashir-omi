import 'dart:convert';
import 'dart:io';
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
    this.about = '',
    this.photoPath,
  });

  final String id;
  final String name;
  final String username;
  final String phone;
  final UserRole role;
  final String about;
  final String? photoPath;

  UserProfile copyWith({
    String? name,
    String? username,
    String? phone,
    UserRole? role,
    String? about,
    String? photoPath,
  }) {
    return UserProfile(
      id: id,
      name: name ?? this.name,
      username: username ?? this.username,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      about: about ?? this.about,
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
  static const _kAbout = 'auth_about';
  static const _kPhoto = 'auth_photo';

  /// Converts a local image file into a compact base64 data URI for profile sync.
  static Future<String?> encodeAvatarDataUrl(String? rawPath) async {
    if (rawPath == null || rawPath.isEmpty) return null;
    if (rawPath.startsWith('data:image/') ||
        rawPath.startsWith('http://') ||
        rawPath.startsWith('https://')) {
      return rawPath;
    }
    try {
      final file = File(rawPath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      // Keep synced payload compact (~<=180 KB raw) so Supabase profile queries stay fast.
      if (bytes.length > 180 * 1024) return null;
      return 'data:image/jpeg;base64,${base64Encode(bytes)}';
    } catch (_) {
      return null;
    }
  }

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
      about: prefs.getString(_kAbout) ?? '',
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
    await prefs.setString(_kAbout, profile.about);
    if (profile.photoPath != null) {
      await prefs.setString(_kPhoto, profile.photoPath!);
    } else {
      await prefs.remove(_kPhoto);
    }
  }

  Future<void> updateRemoteProfile({
    required String userId,
    String? name,
    UserRole? role,
    String? avatarUrl,
  }) async {
    if (!AppConstants.isSupabaseConfigured) return;
    final coreUpdates = <String, dynamic>{};
    if (name != null) coreUpdates['name'] = name;
    if (role != null) coreUpdates['role'] = role.value;
    if (coreUpdates.isNotEmpty) {
      await Supabase.instance.client
          .from('profiles')
          .update(coreUpdates)
          .eq('id', userId);
    }
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      try {
        await Supabase.instance.client
            .from('profiles')
            .update({'avatar_url': avatarUrl})
            .eq('id', userId);
      } catch (_) {
        // Ignore if `avatar_url` column has not been migrated in Supabase yet
      }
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
      final avatarDataUrl = await encodeAvatarDataUrl(photoPath);
      await client.from('profiles').upsert({
        'id': uid,
        'name': name.trim(),
        'username': normalizedUsername,
        'phone': normalizedPhone,
        'role': role.value,
      });
      if (avatarDataUrl != null) {
        try {
          await client
              .from('profiles')
              .update({'avatar_url': avatarDataUrl})
              .eq('id', uid);
        } catch (_) {}
      }
      final profile = UserProfile(
        id: uid,
        name: name.trim(),
        username: normalizedUsername,
        phone: normalizedPhone,
        role: role,
        photoPath: avatarDataUrl ?? photoPath,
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
        photoPath: row['avatar_url'] as String?,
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
