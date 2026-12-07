import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/glass_button.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../../ml/danger_sound_classifier.dart';
import '../../danger_alerts/danger_alert_service.dart';

/// Sound Alerts screen matching `Lafzio: Sound Alerts` HTML redesign.
class SoundAlertsScreen extends StatelessWidget {
  const SoundAlertsScreen({
    super.key,
    required this.dangerService,
  });

  final DangerAlertService dangerService;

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
            listenable: dangerService,
            builder: (context, _) {
              final bgEnabled = dangerService.backgroundEnabled;
              final statusText = dangerService.errorMessage ??
                  (bgEnabled
                      ? 'Listening while the app is open'
                      : 'Paused outside calls');

              return ListView(
                padding: const EdgeInsets.fromLTRB(0, 12, 0, 40),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: GlassButton(
                        icon: Icons.chevron_left_rounded,
                        iconSize: 26,
                        semanticLabel: 'Back',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sound Alerts',
                          style: AppTextStyles.onboardingTitle(c.text),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Lafzio listens for danger, and tells you with a flash and a strong vibration.',
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.4,
                            color: c.sec,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
                    child: GlassContainer(
                      borderRadius: 20,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _SoundCardRow(
                            minHeight: 76,
                            icon: Icons.hearing_disabled_rounded,
                            tileColor: c.tileEar,
                            title: 'Background detection',
                            subtitleWidget: Row(
                              children: [
                                _EqualizerBars(active: bgEnabled),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    statusText,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.3,
                                      color: c.sec,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            trailing: CupertinoSwitch(
                              value: bgEnabled,
                              activeTrackColor: c.accent,
                              onChanged: dangerService.setBackgroundEnabled,
                            ),
                          ),
                          Divider(
                            height: 0.5,
                            thickness: 0.5,
                            indent: 58,
                            color: c.sep,
                          ),
                          _SoundCardRow(
                            minHeight: 68,
                            icon: Icons.videocam_outlined,
                            tileColor: c.accent,
                            title: 'During video calls',
                            subtitleWidget: Text(
                              'Always on, for your safety',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.3,
                                color: c.sec,
                              ),
                            ),
                            trailing: Text(
                              'Always on',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 12, 28, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.lock_outline_rounded,
                            size: 15,
                            color: c.sec,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Sound is analysed on your phone. No audio is sent to our servers.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: c.sec,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 26, 24, 8),
                    child: Text(
                      'RECENT ALERTS',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.25,
                        color: c.sec,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: dangerService.history.isEmpty
                        ? GroupedCard(
                            children: [
                              SizedBox(
                                height: 64,
                                child: Center(
                                  child: Text(
                                    'No dangerous sounds detected yet.',
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: c.sec,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : GroupedCard(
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

class _SoundCardRow extends StatelessWidget {
  const _SoundCardRow({
    required this.minHeight,
    required this.icon,
    required this.tileColor,
    required this.title,
    required this.subtitleWidget,
    required this.trailing,
  });

  final double minHeight;
  final IconData icon;
  final Color tileColor;
  final String title;
  final Widget subtitleWidget;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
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
                  subtitleWidget,
                ],
              ),
            ),
            const SizedBox(width: 10),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _EqualizerBars extends StatefulWidget {
  const _EqualizerBars({required this.active});

  final bool active;

  @override
  State<_EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<_EqualizerBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant _EqualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final animate = widget.active && !disableAnim;
    final barColor = widget.active ? c.green : c.secFaint;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        return SizedBox(
          height: 12,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(5, (i) {
              double scale = 0.3;
              if (animate) {
                final t = (_ctrl.value + i * 0.15) % 1.0;
                final wave = t < 0.5 ? t * 2.0 : (1.0 - t) * 2.0;
                scale = 0.3 + 0.7 * wave;
              } else if (widget.active) {
                scale = i.isEven ? 0.8 : 0.5;
              }
              return Container(
                width: 3,
                height: 12 * scale,
                margin: EdgeInsets.only(right: i < 4 ? 2 : 0),
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
