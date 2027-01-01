import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/app_design.dart';
import '../services/app_icon.dart';
import '../services/storage_service.dart';
import '../ui/theme/app_theme_tokens.dart';
import '../ui/theme/interaction.dart';

class DesignPicker extends StatefulWidget {
  const DesignPicker({super.key, required this.storage, this.onDesignChanged});

  final StorageService storage;
  final VoidCallback? onDesignChanged;

  @override
  State<DesignPicker> createState() => _DesignPickerState();
}

class _DesignPickerState extends State<DesignPicker> {
  bool _saving = false;

  Future<void> _select(AppDesign design) async {
    if (_saving) return;
    final changed = widget.storage.design != design;
    setState(() => _saving = true);
    try {
      await widget.storage.setDesign(design);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save your design.')),
        );
      }
      return;
    }
    await applyDesignIcon(mounted ? context : null, design);
    if (!mounted) return;
    setState(() => _saving = false);
    if (changed) widget.onDesignChanged?.call();
  }

  String get _heading {
    if (kIsWeb) return 'Theme and browser icon';
    return switch (defaultTargetPlatform) {
      TargetPlatform.macOS => 'Theme and Dock icon',
      TargetPlatform.linux || TargetPlatform.windows => 'Theme and window icon',
      _ => 'Theme and app icon',
    };
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_heading, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          ValueListenableBuilder(
            valueListenable: widget.storage.designListenable,
            builder: (context, selected, _) => LayoutBuilder(
              builder: (context, bounds) {
                final stack = bounds.maxWidth <
                    170 + MediaQuery.textScalerOf(context).scale(18) * 8;
                final width =
                    stack ? bounds.maxWidth : (bounds.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    for (final design in AppDesign.values)
                      SizedBox(
                        width: width,
                        child: _DesignOption(
                          design: design,
                          selected: selected == design,
                          onTap: _saving ? null : () => _select(design),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ]),
      );
}

class _DesignOption extends StatelessWidget {
  const _DesignOption(
      {required this.design, required this.selected, required this.onTap});

  final AppDesign design;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = AppStyle(design);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.md),
      side: BorderSide(
          color: selected ? style.signal : context.appStyle.outlineStrong,
          width: selected ? 1.5 : 1),
    );
    return Semantics(
      selected: selected,
      button: true,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: style.background,
        shape: shape,
        child: AppInkWell(
          onTap: onTap,
          shape: shape,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(design.iconAsset,
                    width: 34,
                    height: 34,
                    cacheWidth: 102,
                    excludeFromSemantics: true),
              ),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(design.label,
                      style: style.display(
                          size: style.isShortwave ? 18 : 15,
                          color: style.textPrimary))),
              if (selected)
                Icon(Icons.check_circle, color: style.signal, size: 18),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Finish the change even if the sheet closed while writing preferences.
Future<void> applyDesignIcon(BuildContext? context, AppDesign design) async {
  while (!await AppIcon.apply(design) && context != null && context.mounted) {
    final retry = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Icon unchanged'),
        content: const Text(
            'Your design was saved, but this device could not change the icon.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Retry')),
        ],
      ),
    );
    if (retry != true) return;
  }
}
