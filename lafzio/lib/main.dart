//filhal test karna


import 'package:flutter/material.dart';
import 'features/danger_alerts/danger_alert_banner.dart';
import 'features/danger_alerts/danger_alert_service.dart';
import 'ml/danger_sound_classifier.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DangerModuleTestApp());
}

class DangerModuleTestApp extends StatelessWidget {
  const DangerModuleTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0F766E),
        useMaterial3: true,
      ),
      home: const DangerTestScreen(),
    );
  }
}

class DangerTestScreen extends StatefulWidget {
  const DangerTestScreen({super.key});

  @override
  State<DangerTestScreen> createState() => _DangerTestScreenState();
}

class _DangerTestScreenState extends State<DangerTestScreen> {
  final DangerAlertService _service = DangerAlertService();

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) {
        return Stack(
          children: [
            Scaffold(
              appBar: AppBar(
                title: const Text('Lafzio • Surround Sound Monitor'),
              ),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _service.isMonitoring
                                ? 'Listening (16 kHz on-device YAMNet)'
                                : 'Monitor Idle',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          LinearProgressIndicator(
                            value: (_service.currentAudioLevel * 4)
                                .clamp(0.0, 1.0),
                            minHeight: 10,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          if (_service.errorMessage != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _service.errorMessage!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ],
                          const SizedBox(height: 12),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Background Danger Alerts'),
                            subtitle: const Text('Optional outside calls'),
                            value: _service.backgroundEnabled,
                            onChanged: _service.setBackgroundEnabled,
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Video Call Mode (Mandatory)'),
                            subtitle: const Text('Locks monitoring ON during call'),
                            value: _service.inCallMode,
                            onChanged: _service.setCallMode,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Test Visual Alert Banner (Stub Trigger)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: DangerType.values.map((type) {
                      return FilledButton.tonal(
                        onPressed: () => _service.simulateHazard(type),
                        child: Text(type.title),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Detection Log',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (_service.history.isEmpty)
                    const Text('No dangerous sounds detected yet.')
                  else
                    ..._service.history.map((item) {
                      final pct = (item.confidence * 100).toStringAsFixed(0);
                      final time =
                          '${item.timestamp.hour.toString().padLeft(2, '0')}:${item.timestamp.minute.toString().padLeft(2, '0')}:${item.timestamp.second.toString().padLeft(2, '0')}';
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.warning_amber_rounded),
                        title: Text('${item.type.title} ($pct%)'),
                        subtitle: Text('${item.rawLabel} at $time'),
                      );
                    }),
                ],
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: DangerAlertBanner(
                detection: _service.activeAlert,
                onDismiss: _service.dismissAlert,
              ),
            ),
          ],
        );
      },
    );
  }
}