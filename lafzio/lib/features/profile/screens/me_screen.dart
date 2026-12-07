import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../auth/auth_controller.dart';
import '../../danger_alerts/danger_alert_service.dart';
import 'edit_profile_screen.dart';

/// Profile & settings hub matching `Lafzio: Me` HTML redesign.
class MeScreen extends StatelessWidget {
  const MeScreen({
    super.key,
    required this.auth,
    required this.dangerService,
    required this.onOpenProfile,
    required this.onOpenSoundAlerts,
    required this.onOpenThemeDisplay,
    required this.onOpenHelp,
    required this.onLogout,
  });

  final AuthController auth;
  final DangerAlertService dangerService;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSoundAlerts;
  final VoidCallback onOpenThemeDisplay;
  final VoidCallback onOpenHelp;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final topGlow = Color.alphaBlend(c.accentSoft, c.bg);

    return Container(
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
          listenable: Listenable.merge([auth, dangerService]),
          builder: (context, _) {
            final user = auth.currentUser;
            final name = user?.name ?? 'User';

            return CustomScrollView(
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    children: [
                      const SizedBox(height: 36),
                      ProfileRingAvatar(
                        name: name,
                        photoPath: user?.photoPath,
                        size: 116,
                        badgeIcon: Icons.edit_outlined,
                        badgeSize: 38,
                        semanticLabel: 'Open profile',
                        onTap: onOpenProfile,
                      ),
                      const SizedBox(height: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          name,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                            color: c.text,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '@${user?.username ?? 'user'} · ${user?.role.title ?? ''}',
                        style: TextStyle(fontSize: 15, color: c.accent),
                      ),
                      const SizedBox(height: 14),
                      GestureDetector(
                        onTap: onOpenProfile,
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: c.accentSoft,
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Edit profile',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: c.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
                        child: GroupedCard(
                          children: [
                            _MeMenuRow(
                              icon: Icons.hearing_disabled_rounded,
                              tileColor: c.tileEar,
                              title: 'Sound Alerts',
                              trailingText:
                                  dangerService.backgroundEnabled ? 'On' : 'Off',
                              onTap: onOpenSoundAlerts,
                            ),
                            _MeMenuRow(
                              icon: Icons.palette_outlined,
                              tileColor: c.accent,
                              title: 'Theme & Display',
                              onTap: onOpenThemeDisplay,
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                        child: GroupedCard(
                          children: [
                            _MeMenuRow(
                              icon: Icons.help_outline_rounded,
                              tileColor: const Color(0xFFE9E4D3),
                              iconColor: const Color(0xFF1A1A1C),
                              title: 'Help & Support',
                              onTap: onOpenHelp,
                            ),
                          ],
                        ),
                      ),
                      const Expanded(child: SizedBox(height: 44)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 128),
                        child: GestureDetector(
                          onTap: onLogout,
                          child: GlassContainer(
                            height: 56,
                            borderRadius: 28,
                            borderColor: c.hairline,
                            borderWidth: 0.5,
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.logout_rounded,
                                  size: 20,
                                  color: Color(0xFFE5442C),
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Log out',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFE5442C),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MeMenuRow extends StatelessWidget {
  const _MeMenuRow({
    required this.icon,
    required this.tileColor,
    required this.title,
    required this.onTap,
    this.iconColor,
    this.trailingText,
  });

  final IconData icon;
  final Color tileColor;
  final Color? iconColor;
  final String title;
  final String? trailingText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 66,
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
                child: Icon(icon, size: 18, color: iconColor ?? c.onAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: c.text,
                  ),
                ),
              ),
              if (trailingText != null) ...[
                Text(
                  trailingText!,
                  style: TextStyle(fontSize: 15, color: c.sec),
                ),
                const SizedBox(width: 6),
              ],
              Icon(Icons.chevron_right_rounded, size: 20, color: c.secFaint),
            ],
          ),
        ),
      ),
    );
  }
}
