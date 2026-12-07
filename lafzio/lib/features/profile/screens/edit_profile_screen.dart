import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_button.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../auth/auth_controller.dart';
import '../../auth/auth_repository.dart';

/// Shared conic-ring avatar + floating action badge used by `MeScreen` and `EditProfileScreen`.
class ProfileRingAvatar extends StatelessWidget {
  const ProfileRingAvatar({
    super.key,
    required this.name,
    required this.photoPath,
    required this.size,
    required this.badgeIcon,
    required this.badgeSize,
    required this.semanticLabel,
    this.onTap,
  });

  final String name;
  final String? photoPath;
  final double size;
  final IconData badgeIcon;
  final double badgeSize;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final outerSize = size + 16;

    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticLabel,
      child: GestureDetector(
        onTap: onTap,
        child: ExcludeSemantics(
          child: SizedBox(
            width: outerSize,
            height: outerSize,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      colors: [
                        const Color(0xFF5BE0FF),
                        c.accent,
                        const Color(0xFF7B5CD6),
                        const Color(0xFF5BE0FF),
                      ],
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.bg,
                    ),
                    child: AppAvatar(
                      name: name,
                      size: size,
                      paletteIndex: 2,
                      avatarUrl: photoPath,
                    ),
                  ),
                ),
                Positioned(
                  right: 2,
                  bottom: 4,
                  child: Container(
                    width: badgeSize,
                    height: badgeSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.accent,
                      border: Border.all(color: c.bg, width: 3),
                    ),
                    alignment: Alignment.center,
                    child: Icon(badgeIcon, size: 18, color: c.onAccent),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Profile editor screen matching `Lafzio: Profile` & `Profile: photo options` HTML.
/// Critical account fields (`Username` and `Phone`) are displayed read-only with no edit option.
class EditProfileScreen extends StatelessWidget {
  EditProfileScreen({
    super.key,
    required this.auth,
  });

  final AuthController auth;
  final ImagePicker _picker = ImagePicker();

  Future<void> _openPhotoOptions(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _PhotoOptionsSheet(),
    );
    if (source == null) return;
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 256,
      maxHeight: 256,
      imageQuality: 65,
    );
    if (file != null) {
      await auth.updateProfile(photoPath: file.path);
    }
  }

  Future<void> _editTextField(
    BuildContext context, {
    required String title,
    required String initialValue,
    required String hint,
    required ValueChanged<String> onSave,
    bool allowEmpty = false,
  }) async {
    final ctrl = TextEditingController(text: initialValue);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null) return;
    if (!allowEmpty && result.isEmpty) return;
    onSave(result);
  }

  Future<void> _pickRole(BuildContext context, UserRole current) async {
    final picked = await showModalBottomSheet<UserRole>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.colors;
        return Container(
          decoration: BoxDecoration(
            color: c.bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: c.ringTrack,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'I communicate by',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              GroupedCard(
                children: [
                  for (final role in UserRole.values)
                    GroupedRow(
                      icon: role == UserRole.deaf
                          ? Icons.pan_tool_outlined
                          : Icons.mic_none_rounded,
                      tileColor:
                          role == UserRole.deaf ? c.accent : c.tileEar,
                      title: role.title,
                      subtitle: role.subtitle,
                      trailing: current == role
                          ? Icon(Icons.check_rounded, color: c.accent)
                          : null,
                      onTap: () => Navigator.of(ctx).pop(role),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
    if (picked != null && picked != current) {
      await auth.updateProfile(role: picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final topGlow = Color.alphaBlend(c.accentSoft, c.bg);

    return Scaffold(
      backgroundColor: c.bg,
      body: Container(
        decoration: BoxDecoration(
          color: c.bg,
          gradient: RadialGradient(
            center: const Alignment(0, -1.06),
            radius: 1.05,
            stops: const [0.0, 0.72],
            colors: [topGlow, c.bg],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: auth,
            builder: (context, _) {
              final user = auth.currentUser;
              final name = user?.name ?? 'User';
              final username = user?.username ?? '';
              final phone = user?.phone ?? '';
              final about = user?.about ?? '';
              final role = user?.role ?? UserRole.hearing;

              return ListView(
                padding: const EdgeInsets.fromLTRB(0, 12, 0, 50),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        GlassButton(
                          icon: Icons.chevron_left_rounded,
                          iconSize: 26,
                          semanticLabel: 'Back',
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Profile',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            color: c.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  Center(
                    child: Column(
                      children: [
                        ProfileRingAvatar(
                          name: name,
                          photoPath: user?.photoPath,
                          size: 160,
                          badgeIcon: Icons.camera_alt_outlined,
                          badgeSize: 46,
                          semanticLabel: 'Change profile photo',
                          onTap: () => _openPhotoOptions(context),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Tap the photo to change it',
                          style: TextStyle(fontSize: 13, color: c.sec),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
                    child: GroupedCard(
                      dividerIndent: 58,
                      children: [
                        _ProfileFieldRow(
                          icon: Icons.person_outline_rounded,
                          tileColor: c.accent,
                          label: 'Name',
                          value: name,
                          trailing: Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: c.sec,
                          ),
                          onTap: () => _editTextField(
                            context,
                            title: 'Display name',
                            initialValue: name,
                            hint: 'Enter your name',
                            onSave: (v) => auth.updateProfile(name: v),
                          ),
                        ),
                        _ProfileFieldRow(
                          icon: Icons.info_outline_rounded,
                          tileColor: c.tileType,
                          label: 'About',
                          value: about.isEmpty ? 'Set about' : about,
                          valueColor: about.isEmpty ? c.accent : c.text,
                          trailing: Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: c.sec,
                          ),
                          onTap: () => _editTextField(
                            context,
                            title: 'About',
                            initialValue: about,
                            hint: 'Tell friends about you',
                            allowEmpty: true,
                            onSave: (v) => auth.updateProfile(about: v),
                          ),
                        ),
                        // Critical identity fields: read-only, no edit affordance
                        _ProfileFieldRow(
                          icon: Icons.alternate_email_rounded,
                          tileColor: c.tileBell,
                          label: 'Username',
                          value: username.isEmpty ? '—' : '@$username',
                        ),
                        _ProfileFieldRow(
                          icon: Icons.phone_outlined,
                          tileColor: c.tileLock,
                          label: 'Phone',
                          value: phone.isEmpty ? '—' : phone,
                        ),
                        _ProfileFieldRow(
                          icon: Icons.mic_none_rounded,
                          tileColor: c.tileEar,
                          label: 'I communicate by',
                          value: role.title,
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: c.secFaint,
                          ),
                          onTap: () => _pickRole(context, role),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ProfileFieldRow extends StatelessWidget {
  const _ProfileFieldRow({
    required this.icon,
    required this.tileColor,
    required this.label,
    required this.value,
    this.valueColor,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color tileColor;
  final String label;
  final String value;
  final Color? valueColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final content = SizedBox(
      height: 76,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: tileColor,
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 18, color: c.onAccent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.sec,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: valueColor ?? c.text,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

class _PhotoOptionsSheet extends StatelessWidget {
  const _PhotoOptionsSheet();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border(top: BorderSide(color: c.glassBorder)),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 5,
            decoration: BoxDecoration(
              color: c.ringTrack,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Profile photo',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: c.text,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          GroupedCard(
            children: [
              _SheetOptionRow(
                icon: Icons.photo_library_outlined,
                tileColor: c.accent,
                title: 'Choose from gallery',
                subtitle: 'Pick an existing photo',
                onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              ),
              _SheetOptionRow(
                icon: Icons.camera_alt_outlined,
                tileColor: c.tileEar,
                title: 'Take a photo',
                subtitle: 'Use your camera',
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: GlassContainer(
              height: 54,
              borderRadius: 27,
              borderColor: c.hairline,
              borderWidth: 0.5,
              child: Center(
                child: Text(
                  'Cancel',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: c.accent,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetOptionRow extends StatelessWidget {
  const _SheetOptionRow({
    required this.icon,
    required this.tileColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color tileColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 70,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: tileColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 18, color: c.onAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13, color: c.sec),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: c.secFaint),
            ],
          ),
        ),
      ),
    );
  }
}
