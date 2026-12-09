import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../services/cloud.dart';
import '../ui/brand.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import '../ui/art.dart';

class PausedScreen extends StatelessWidget {
  const PausedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cloud = context.watch<Cloud>();
    final c = context.c;
    final update = cloud.maintenance.isEmpty;
    final title = update ? 'Time to update' : 'Back soon';
    final body = update
        ? 'This version of ${AppConfig.appName} is no longer supported. Update to version ${cloud.minVersion} or newer to keep going.'
        : cloud.maintenance;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(pagePad),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Brand(size: 30)),
                    const SizedBox(height: 24),
                    Panel(
                      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(child: IconSquare(update ? Icons.system_update_outlined : Icons.build_outlined, size: 56, color: update ? c.accent : c.warn)),
                          const SizedBox(height: 16),
                          Text(title, textAlign: TextAlign.center, style: context.tt.headlineSmall),
                          const SizedBox(height: 8),
                          Text(
                            body,
                            textAlign: TextAlign.center,
                            style: context.tt.bodyMedium?.copyWith(color: c.muted),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_circle_outline_rounded, size: 16, color: c.ok),
                              const SizedBox(width: 6),
                              Flexible(child: Text('Everything you saved is safe on this device.', style: context.tt.bodySmall)),
                            ],
                          ),
                          const SizedBox(height: 22),
                          PrimaryButton(label: 'Check again', icon: Icons.refresh_rounded, loading: cloud.state == SyncState.syncing, onPressed: cloud.sync),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
