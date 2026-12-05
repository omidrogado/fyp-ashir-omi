import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../auth/auth_controller.dart';
import '../../danger_alerts/danger_alert_service.dart';

/// Profile & settings hub matching `Me, signs and help` in `lafzio-ui.html`.
class MeScreen extends StatelessWidget {
  const MeScreen({
    super.key,
    required this.auth,
    required this.dangerService,
    required this.onOpenSoundAndTheme,
    required this.onOpenHelp,
    required this.onLogout,
  });

  final AuthController auth;
  final DangerAlertService dangerService;
  final VoidCallback onOpenSoundAndTheme;
  final VoidCallback onOpenHelp;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: Listenable.merge([auth, dangerService]),
      builder: (context, _) {
        final user = auth.currentUser;
        final name = user?.name ?? 'User';
        final photo = user?.photoPath;

        return SafeArea(
          bottom: false,
          child: ColoredBox(
            color: c.bgGrouped,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 28, 16, 110),
              children: [
                Column(
                  children: [
                    if (photo != null && File(photo).existsSync())
                      ClipOval(
                        child: Image.file(
                          File(photo),
                          width: 88,
                          height: 88,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      AppAvatar(name: name, size: 88, paletteIndex: 2),
                    const SizedBox(height: 10),
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '@${user?.username ?? 'user'} · ${user?.role.title ?? ''}',
                      style: TextStyle(fontSize: 14, color: c.accent),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                GroupedCard(
                  children: [
                    GroupedRow(
                      icon: Icons.hearing_disabled_rounded,
                      tileColor: c.tileEar,
                      title: 'Sound Alerts',
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            dangerService.backgroundEnabled ? 'On' : 'Off',
                            style: TextStyle(fontSize: 15, color: c.sec),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_right_rounded, color: c.sec),
                        ],
                      ),
                      onTap: onOpenSoundAndTheme,
                    ),
                    GroupedRow(
                      icon: Icons.palette_outlined,
                      tileColor: c.accent,
                      title: 'Theme & Display',
                      trailing: Icon(Icons.chevron_right_rounded, color: c.sec),
                      onTap: onOpenSoundAndTheme,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                GroupedCard(
                  children: [
                    GroupedRow(
                      icon: Icons.help_outline_rounded,
                      tileColor: c.tileHelp,
                      title: 'Help & Support',
                      trailing: Icon(Icons.chevron_right_rounded, color: c.sec),
                      onTap: onOpenHelp,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                GroupedCard(
                  children: [
                    GroupedRow(
                      icon: Icons.logout_rounded,
                      tileColor: c.danger,
                      title: 'Log out',
                      onTap: onLogout,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
