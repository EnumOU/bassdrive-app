import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'interactive_tile.dart';

const _address = 'support@enum.ee';
const _tips = MethodChannel('enum.player/tips');
const _help = 'https://enum.ee/support.html?app=bassdrive';

const stationDonationTooltip = 'Donate to Bassdrive via PayPal';

// Match the station's PayPal button on www.bassdrive.com. The listener
// chooses the amount on PayPal, separately from any tip to the app developer.
final _stationDonation = Uri.https('www.paypal.com', '/cgi-bin/webscr', {
  'cmd': '_xclick',
  'business': 'donate@bassdrive.com',
  'item_name': 'BASSDRIVE DONATIONS',
  'item_number': '001',
  'no_note': '1',
  'currency_code': 'USD',
  'tax': '0',
  'lc': 'US',
  'bn': 'PP-DonationsBF',
});

Future<void> donateToBassdrive(BuildContext context) =>
    _open(context, _stationDonation);

Future<String> _details() async {
  final platform = kIsWeb ? 'Web' : defaultTargetPlatform.name;
  try {
    return '${(await PackageInfo.fromPlatform()).version} · $platform';
  } catch (_) {
    return platform;
  }
}

Future<void> _open(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // The device may not have a handler for this scheme.
  }
  if (context.mounted) {
    await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Couldn’t open link'),
              content: SelectableText(
                  uri.scheme == 'mailto' ? _address : uri.toString()),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'))
              ],
            ));
  }
}

class EnumSupport extends StatefulWidget {
  const EnumSupport({super.key});
  @override
  State<EnumSupport> createState() => _EnumSupportState();
}

class _EnumSupportState extends State<EnumSupport> {
  String? price;
  String? result;
  bool busy = false;
  String details = '';
  bool get ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  @override
  void initState() {
    super.initState();
    _details().then((value) {
      if (mounted) setState(() => details = value);
    });
    if (ios) _loadTip();
  }

  Future<void> _loadTip() async {
    try {
      final value = await _tips.invokeMethod<String>('price');
      if (mounted) setState(() => price = value);
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  Future<void> _buy() async {
    if (busy) return;
    setState(() {
      busy = true;
      result = null;
    });
    String? status;
    try {
      status = await _tips.invokeMethod<String>('buy', price);
    } on PlatformException {
      status = 'failed';
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      result = switch (status) {
        'verified' => 'Thank you for supporting us!',
        'pending' => 'Pending approval',
        'cancelled' => null,
        _ => 'Couldn’t confirm the purchase.',
      };
    });
  }

  void _helpDialog() {
    final body = Uri.encodeComponent('\n\nBassdrive $details');
    showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Get help'),
                content: const SelectableText(_address),
                actions: [
                  TextButton(
                      onPressed: () => _open(context, Uri.parse(_help)),
                      child: const Text('Support page')),
                  FilledButton(
                      onPressed: () => _open(
                          context,
                          Uri.parse(
                              'mailto:$_address?subject=Bassdrive%20Support&body=$body')),
                      child: const Text('Email us')),
                ]));
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        const Divider(),
        InteractiveTile(
            leading: const Icon(Icons.help_outline),
            title: const Text('Get help'),
            onTap: _helpDialog),
        InteractiveTile(
            leading: const Icon(Icons.chat_bubble_outline),
            title: const Text('Send feedback'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => _open(context,
                Uri.parse('https://enum.ee/feedback.html?app=bassdrive'))),
        if (price != null ||
            (!ios &&
                (kIsWeb || const bool.fromEnvironment('ENUM_DIRECT')))) ...[
          const Divider(),
          InteractiveTile(
              leading: const Icon(Icons.favorite_border),
              title: const Text('Support our work'),
              subtitle: Text(result ??
                  'Optional tips go to Enum for developing the player.'),
              trailing:
                  busy ? const CircularProgressIndicator() : Text(price ?? '↗'),
              onTap: ios
                  ? _buy
                  : () => _open(
                      context, Uri.parse('https://enum.ee/contribute.html'))),
        ]
      ]);
}
