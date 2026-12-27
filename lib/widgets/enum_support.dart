import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import 'interactive_tile.dart';

const _address = 'support@enum.ee';
const _tips = MethodChannel('enum.player/tips');
const _help = 'https://enum.ee/support.html?app=bassdrive';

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
            onTap: () => showDialog<void>(
                context: context,
                builder: (_) => FeedbackDialog(details: details))),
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

Future<void> sendFeedback(Map<String, String> payload) async {
  final client = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20)));
  try {
    final response = await client.post('https://feedback.enum.ee/v1/feedback',
        data: payload);
    if (response.statusCode != 202 ||
        response.data is! Map ||
        response.data['accepted'] != true) {
      throw const FormatException('Unconfirmed feedback');
    }
  } finally {
    client.close();
  }
}

class FeedbackDialog extends StatefulWidget {
  const FeedbackDialog(
      {super.key, required this.details, this.send = sendFeedback});
  final String details;
  final Future<void> Function(Map<String, String>) send;
  @override
  State<FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<FeedbackDialog> {
  final message = TextEditingController();
  final email = TextEditingController();
  String category = 'other';
  bool include = true, busy = false, failed = false, sent = false;
  Map<String, String>? last;
  String? id;
  @override
  void dispose() {
    message.dispose();
    email.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    final fields = {
      'app': 'bassdrive',
      'category': category,
      'message': message.text.trim(),
      'email': email.text.trim(),
      'details': include ? widget.details : ''
    };
    if (!mapEquals(fields, last)) {
      last = fields;
      id = const Uuid().v4();
    }
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await widget.send({...fields, 'id': id!});
      if (mounted) setState(() => sent = true);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reply = email.text.trim();
    final valid = reply.isEmpty ||
        (reply.length <= 254 &&
            RegExp(r'^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$').hasMatch(reply));
    final ready = valid &&
        message.text.trim().isNotEmpty &&
        message.text.trim().length <= 4000 &&
        !busy;
    return AlertDialog(
      scrollable: true,
      title: Text(sent ? 'Thanks for your feedback' : 'Send feedback'),
      content: sent
          ? null
          : SizedBox(
              width: 420,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text(
                    'Sent privately to Enum about Bassdrive. Leave out sensitive information, including sync recovery phrases.'),
                DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: const [
                      DropdownMenuItem(value: 'idea', child: Text('Idea')),
                      DropdownMenuItem(value: 'bug', child: Text('Bug')),
                      DropdownMenuItem(value: 'other', child: Text('Other'))
                    ],
                    onChanged:
                        busy ? null : (v) => setState(() => category = v!)),
                TextField(
                    controller: message,
                    minLines: 3,
                    maxLines: 8,
                    maxLength: 4000,
                    enabled: !busy,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                        labelText: 'Message',
                        errorText: message.text.trim().length > 4000
                            ? 'Please shorten your message.'
                            : null)),
                TextField(
                    controller: email,
                    enabled: !busy,
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                        labelText: 'Reply email (optional)',
                        errorText: valid ? null : 'Check your email address.')),
                if (widget.details.isNotEmpty)
                  CheckboxListTile(
                      value: include,
                      title: Text(widget.details),
                      contentPadding: EdgeInsets.zero,
                      onChanged:
                          busy ? null : (v) => setState(() => include = v!)),
                if (failed) ...[
                  const SelectableText(
                      'Couldn’t confirm delivery. Retry or email $_address.'),
                  TextButton(
                      onPressed: () =>
                          Clipboard.setData(ClipboardData(text: message.text)),
                      child: const Text('Copy message')),
                ]
              ])),
      actions: [
        TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: Text(sent ? 'Done' : 'Cancel')),
        if (!sent)
          FilledButton(
              onPressed: ready ? submit : null,
              child: Text(busy
                  ? 'Sending…'
                  : failed
                      ? 'Retry'
                      : 'Send')),
      ],
    );
  }
}
