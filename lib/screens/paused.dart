import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../services/cloud.dart';
import '../ui/glass.dart';
import '../ui/logo.dart';
import '../ui/theme.dart';

class PausedScreen extends StatelessWidget {
  const PausedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cloud = context.watch<Cloud>();
    final d = context.d;
    final update = cloud.maintenance.isEmpty;
    final title = update ? 'Time to update' : 'Back soon';
    final body = update
        ? 'This version of ${AppConfig.appName} is no longer supported. Update to version ${cloud.minVersion} or newer to keep going.'
        : cloud.maintenance;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Logo(size: 64, animated: true),
                    const SizedBox(height: 24),
                    Glass(
                      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                      child: Column(
                        children: [
                          IconBubble(update ? Icons.system_update_rounded : Icons.build_circle_rounded, size: 52),
                          const SizedBox(height: 16),
                          Text(title, textAlign: TextAlign.center, style: context.tt.headlineSmall),
                          const SizedBox(height: 8),
                          Text(
                            body,
                            textAlign: TextAlign.center,
                            style: context.tt.bodyMedium?.copyWith(color: d.muted, height: 1.45),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Everything you saved is safe on this device.',
                            textAlign: TextAlign.center,
                            style: context.tt.bodySmall,
                          ),
                          const SizedBox(height: 22),
                          PrimaryButton(
                            label: 'Check again',
                            icon: Icons.refresh_rounded,
                            expand: true,
                            loading: cloud.state == SyncState.syncing,
                            onPressed: cloud.sync,
                          ),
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
