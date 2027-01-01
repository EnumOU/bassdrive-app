import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../screens/listening_stats_screen.dart';
import '../services/download_service.dart';
import '../services/storage_service.dart';
import '../services/sync/app_sync_service.dart';
import '../ui/theme/app_theme_tokens.dart';
import '../ui/theme/interaction.dart';
import '../utils/platform_utils.dart';
import 'action_strip.dart';
import 'design_picker.dart';
import 'enum_support.dart';
import 'sync_settings_dialog.dart';
import 'interactive_tile.dart';

extension EndOfEpisodeBehaviorLabel on EndOfEpisodeBehavior {
  String get label => switch (this) {
        EndOfEpisodeBehavior.stop => 'Stop',
        EndOfEpisodeBehavior.nextInShow => 'Next in show',
        EndOfEpisodeBehavior.handoffToLive => 'Switch to live',
      };
}

/// Keep the dismiss button visible while a short window scrolls the controls.
Future<T?> showPlayerSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  Color? backgroundColor,
}) {
  final mac = PlatformUtils.isMacOS;
  Widget content(BuildContext context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!mac)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
                  child: Text(title, style: context.appStyle.display(size: 28)),
                ),
              builder(context),
            ],
          ),
        ),
      );
  if (mac) {
    return showDialog<T>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: context.appStyle.surface,
        insetPadding: const EdgeInsets.all(18),
        constraints: const BoxConstraints(maxWidth: 516),
        clipBehavior: Clip.antiAlias,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 10, 6),
            child: Row(children: [
              Expanded(
                  child:
                      Text(title, style: context.appStyle.display(size: 24))),
              const CloseButton(),
            ]),
          ),
          Flexible(child: content(context)),
        ]),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: backgroundColor,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
    ),
    builder: content,
  );
}

Future<void> showSettingsSheet(
  BuildContext context, {
  required StorageService storageService,
}) async {
  // Changing the design can move the player out of the desktop sidebar.
  final navigator = Navigator.of(context);
  final revealTheme = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  final openStats = await showPlayerSheet<bool>(
    context: context,
    title: 'Settings',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesignPicker(
          storage: storageService,
          onDesignChanged: revealTheme
              ? () {
                  if (context.mounted &&
                      ModalRoute.isCurrentOf(context) == true) {
                    Navigator.of(context).pop();
                  }
                }
              : null,
        ),
        if (DownloadService.isSupported)
          ValueListenableBuilder<bool>(
            valueListenable: storageService.autoDownloadListenable,
            builder: (context, enabled, _) => InteractionLayer(
                inset: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: SwitchListTile(
                  hoverColor: Colors.transparent,
                  title: const Text('Auto-cache played episodes'),
                  value: enabled,
                  onChanged: storageService.setAutoDownloadEnabled,
                  activeThumbColor: context.appStyle.onSignal,
                  activeTrackColor: context.appStyle.signal,
                )),
          ),
        ValueListenableBuilder<EndOfEpisodeBehavior>(
          valueListenable: storageService.endOfEpisodeBehaviorListenable,
          builder: (context, behavior, _) => _EpisodeEndMenu(
            behavior: behavior,
            onSelected: storageService.setEndOfEpisodeBehavior,
          ),
        ),
        InteractiveTile(
          leading: const Icon(Icons.bar_chart),
          title: const Text('Listening stats'),
          onTap: () => Navigator.pop(context, true),
        ),
        InteractiveTile(
          leading: const Icon(Icons.sync),
          title: const Text('Sync across devices'),
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => SyncSettingsDialog(
              service: AppSyncService.instance,
            ),
          ),
        ),
        const EnumSupport(),
        Divider(color: context.appStyle.outline),
        InteractiveTile(
          leading: const Icon(Icons.history),
          title: const Text('Clear listening progress'),
          onTap: () => _confirmReset(
            context,
            title: 'Clear listening progress?',
            message: storageService.syncState == null
                ? 'Remove all saved playback positions and completion history?'
                : 'Remove playback positions and completion history on all linked devices?',
            action: storageService.clearAllProgress,
          ),
        ),
        InteractiveTile(
          leading: const Icon(Icons.delete_outline),
          title: const Text('Clear all app state'),
          iconColor: context.appStyle.error,
          textColor: context.appStyle.error,
          onTap: () => _confirmReset(
            context,
            title: 'Clear all app state?',
            message: 'Clear saved settings, favourites, followed shows, '
                'and listening history on this device? '
                'Downloaded audio and the download list stay on this device.'
                '${storageService.syncState == null ? '' : ' This also disconnects sync.'}',
            action: () async {
              final previous = storageService.design;
              await storageService.clearAllAppState();
              if (storageService.design == previous) return;
              await applyDesignIcon(
                  context.mounted ? context : null, storageService.design);
            },
          ),
        ),
      ],
    ),
  );

  if (openStats == true && navigator.mounted) {
    await navigator.push<void>(
      MaterialPageRoute(
        builder: (context) =>
            ListeningStatsScreen(storageService: storageService),
      ),
    );
  }
}

Future<void> _confirmReset(
  BuildContext context, {
  required String title,
  required String message,
  required Future<void> Function() action,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: const [ConfirmActions(label: 'Clear')],
    ),
  );

  if (confirmed == true) {
    await action();
  }
}

class _EpisodeEndMenu extends StatelessWidget {
  const _EpisodeEndMenu({required this.behavior, required this.onSelected});

  final EndOfEpisodeBehavior behavior;
  final ValueChanged<EndOfEpisodeBehavior> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: LayoutBuilder(builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
        final stacked = bounds.maxWidth < 320 * scale;
        final width = stacked ? bounds.maxWidth : 156.0 * scale;
        return Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text('When episode ends',
                style: Theme.of(context).textTheme.titleMedium),
            _menu(context, width, stacked ? width : width + 20),
          ],
        );
      }),
    );
  }

  Widget _menu(BuildContext context, double width, double menuWidth) {
    final theme = Theme.of(context);
    return MenuAnchor(
      alignmentOffset: Offset(width - menuWidth, 4),
      menuChildren: [
        for (final option in EndOfEpisodeBehavior.values)
          MenuItemButton(
            requestFocusOnHover: false,
            onPressed: () => onSelected(option),
            style: InteractionLayer.buttonStyle(InteractionLayer.row).copyWith(
              minimumSize: WidgetStatePropertyAll(Size(menuWidth - 10, 42)),
              foregroundColor: WidgetStatePropertyAll(option == behavior
                  ? context.appStyle.signal
                  : context.appStyle.textPrimary),
              textStyle: WidgetStatePropertyAll(theme.textTheme.titleMedium),
            ),
            trailingIcon: option == behavior
                ? Icon(Icons.check_rounded,
                    color: context.appStyle.signal, size: 20)
                : null,
            child: Semantics(
                selected: option == behavior, child: Text(option.label)),
          ),
      ],
      builder: (context, controller, _) => Semantics(
        expanded: controller.isOpen,
        child: SizedBox(
            width: width,
            child: OutlinedButton(
              key: const ValueKey('episode-end-menu'),
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
              style:
                  InteractionLayer.buttonStyle(InteractionLayer.row).copyWith(
                padding: const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 10)),
                minimumSize: const WidgetStatePropertyAll(Size(0, 38)),
              ),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: Text(behavior.label)),
                    const SizedBox(width: 12),
                    Icon(
                        controller.isOpen
                            ? Icons.expand_less
                            : Icons.expand_more,
                        size: 20,
                        color: context.appStyle.textSecondary),
                  ]),
            )),
      ),
    );
  }
}
