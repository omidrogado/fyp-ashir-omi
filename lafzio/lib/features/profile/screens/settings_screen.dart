import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/app_chip.dart';
import '../../../core/widgets/glass_button.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../../ml/danger_sound_classifier.dart';
import '../../danger_alerts/danger_alert_service.dart';

/// Sound Alerts live YAMNet monitor & app appearance settings (SRDS LFR-003, LFR-020).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.dangerService,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final DangerAlertService dangerService;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  IconData _iconFor(DangerType type) => switch (type) {
        DangerType.siren => Icons.local_police_outlined,
        DangerType.fireAlarm => Icons.local_fire_department_outlined,
        DangerType.glassBreak => Icons.warning_amber_rounded,
        DangerType.carHorn => Icons.directions_car_outlined,
        DangerType.scream => Icons.campaign_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bgGrouped,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: dangerService,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Row(
                children: [
                  GlassButton(
                    icon: Icons.chevron_left_rounded,
                    iconSize: 26,
                    semanticLabel: 'Back',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 12),
                  Text('Sound Alerts & Look',
                      style: AppTextStyles.sectionTitle(c.text)),
                ],
              ),
              const SizedBox(height: 20),
              GroupedCard(
                children: [
                  GroupedRow(
                    icon: Icons.hearing_disabled_rounded,
                    tileColor: c.tileEar,
                    title: 'Background Danger Detection',
                    subtitle: dangerService.errorMessage ??
                        (dangerService.isMonitoring
                            ? 'YAMNet listening on-device (mic level ${(dangerService.currentAudioLevel * 100).round()}%)'
                            : 'Paused outside calls'),
                    trailing: Switch(
                      value: dangerService.backgroundEnabled,
                      onChanged: dangerService.setBackgroundEnabled,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Test visual & notification alerts',
                style: AppTextStyles.caption(c.sec),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final type in DangerType.values)
                    AppChip(
                      label: type.title,
                      icon: _iconFor(type),
                      onTap: () => dangerService.simulateHazard(type),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              Text('Theme', style: AppTextStyles.caption(c.sec)),
              const SizedBox(height: 8),
              GroupedCard(
                children: [
                  for (final entry in [
                    (
                      mode: ThemeMode.light,
                      label: 'Light',
                      icon: Icons.light_mode_outlined
                    ),
                    (
                      mode: ThemeMode.dark,
                      label: 'Dark',
                      icon: Icons.dark_mode_outlined
                    ),
                    (
                      mode: ThemeMode.system,
                      label: 'Auto (System)',
                      icon: Icons.brightness_auto_outlined
                    ),
                  ])
                    GroupedRow(
                      icon: entry.icon,
                      tileColor: c.accent,
                      title: entry.label,
                      trailing: themeMode == entry.mode
                          ? Icon(Icons.check_rounded, color: c.accent)
                          : null,
                      onTap: () => onThemeModeChanged(entry.mode),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              Text('Recent Sound Alerts', style: AppTextStyles.caption(c.sec)),
              const SizedBox(height: 8),
              if (dangerService.history.isEmpty)
                GroupedCard(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No dangerous sounds detected yet.',
                        style: AppTextStyles.secondary(c.sec),
                      ),
                    ),
                  ],
                )
              else
                GroupedCard(
                  children: [
                    for (final ev in dangerService.history)
                      GroupedRow(
                        icon: _iconFor(ev.type),
                        tileColor: c.danger,
                        title: ev.type.title,
                        subtitle:
                            '${(ev.confidence * 100).round()}% · ${DateFormatter.chatTime(ev.timestamp)}',
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
