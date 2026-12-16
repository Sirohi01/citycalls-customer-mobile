import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/auth_providers.dart';
import 'ui_kit.dart';

final gateInviteProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, requestId) async {
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get('/service-requests/$requestId/gate-access');
      return Map<String, dynamic>.from(response.data['data'] as Map);
    });

class GateInviteCard extends ConsumerWidget {
  const GateInviteCard({super.key, required this.requestId});

  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gate = ref.watch(gateInviteProvider(requestId));
    return gate.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => TextButton.icon(
        onPressed: () => ref.invalidate(gateInviteProvider(requestId)),
        icon: const Icon(Icons.refresh),
        label: const Text('Retry loading society entry'),
      ),
      data: (info) {
        if (info['eligible'] != true) return const SizedBox.shrink();
        final shared = info['status'] == 'INVITE_SHARED';
        final date = DateTime.tryParse(info['visitDay'] as String? ?? '');
        final visit = [
          if (date != null)
            MaterialLocalizations.of(context).formatMediumDate(date),
          if (info['scheduledSlot'] is String) info['scheduledSlot'] as String,
        ].join(' · ');
        final arrival = switch (info['arrival']) {
          'AT_GATE' => 'Technician reported arrival at the gate.',
          'BLOCKED' => 'Technician needs help getting through the gate.',
          _ => null,
        };
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: UiCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.domain_outlined),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Society entry',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  info['technicianName'] as String? ?? 'Assigned technician',
                ),
                if (visit.isNotEmpty) Text(visit),
                const SizedBox(height: 8),
                Text(
                  shared
                      ? 'Mygate invite shared for ${info['society']}, flat ${info['flat']}.'
                      : 'If your society uses Mygate, create a visiting help invite there and share its code with your technician here.',
                ),
                if (arrival != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    arrival,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        final saved = await showDialog<bool>(
                          context: context,
                          builder: (_) =>
                              _InviteEditor(requestId: requestId, info: info),
                        );
                        if (context.mounted && saved == true) {
                          ref.invalidate(gateInviteProvider(requestId));
                        }
                      },
                      child: Text(
                        shared ? 'Manage invite' : 'Share Mygate invite',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _InviteEditor extends ConsumerStatefulWidget {
  const _InviteEditor({required this.requestId, required this.info});

  final String requestId;
  final Map<String, dynamic> info;

  @override
  ConsumerState<_InviteEditor> createState() => _InviteEditorState();
}

class _InviteEditorState extends ConsumerState<_InviteEditor> {
  final _form = GlobalKey<FormState>();
  late final _society = TextEditingController(
    text: widget.info['society'] as String?,
  );
  late final _tower = TextEditingController(
    text: widget.info['tower'] as String?,
  );
  late final _flat = TextEditingController(
    text: widget.info['flat'] as String?,
  );
  late final _code = TextEditingController(
    text: widget.info['inviteCode'] as String?,
  );
  bool _saving = false;
  String? _error;
  // Refreshed after a 409 so the next tap uses the current visit version.
  late String? _visitVersion = widget.info['visitVersion'] as String?;

  @override
  void dispose() {
    _society.dispose();
    _tower.dispose();
    _flat.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _save({bool remove = false}) async {
    if (_saving || (!remove && !_form.currentState!.validate())) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final dio = ref.read(apiClientProvider).dio;
      final path = '/service-requests/${widget.requestId}/gate-access';
      if (remove) {
        await dio.delete(path);
      } else {
        await dio.put(
          path,
          data: {
            'visitVersion': _visitVersion,
            'society': _society.text.trim(),
            'tower': _tower.text.trim(),
            'flat': _flat.text.trim(),
            'inviteCode': _code.text.trim(),
          },
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on DioException catch (error) {
      if (!mounted) return;
      final body = error.response?.data;
      if (error.response?.statusCode == 409) {
        ref.invalidate(gateInviteProvider(widget.requestId));
        try {
          final latest =
              await ref.read(gateInviteProvider(widget.requestId).future);
          if (!mounted) return;
          if (latest['eligible'] != true) {
            setState(() => _error =
                'This visit can no longer take a gate invite. Check the booking.');
            return;
          }
          _visitVersion = latest['visitVersion'] as String?;
          setState(() => _error =
              'The visit was updated. Check the details and tap Share code again.');
        } catch (_) {
          if (mounted) {
            setState(() => _error = 'Could not refresh the visit. Try again.');
          }
        }
        return;
      }
      setState(
        () => _error = body is Map && body['message'] is String
            ? body['message'] as String
            : 'Could not update the invite. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mygate invite'),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Create or revoke the invite in Mygate. Sharing it here gives the assigned technician the code to show at the gate.',
            ),
            TextFormField(
              controller: _society,
              decoration: const InputDecoration(labelText: 'Society'),
              maxLength: 100,
              validator: (value) =>
                  value!.trim().isEmpty ? 'Enter the society name' : null,
            ),
            TextFormField(
              controller: _tower,
              maxLength: 50,
              decoration: const InputDecoration(labelText: 'Tower (optional)'),
            ),
            TextFormField(
              controller: _flat,
              decoration: const InputDecoration(labelText: 'Flat'),
              maxLength: 30,
              validator: (value) =>
                  value!.trim().isEmpty ? 'Enter the flat number' : null,
            ),
            TextFormField(
              controller: _code,
              maxLength: 6,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Mygate invite code',
              ),
              validator: (value) => RegExp(r'^\d{6}$').hasMatch(value!.trim())
                  ? null
                  : 'Enter the 6-digit code',
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        if (widget.info['status'] == 'INVITE_SHARED')
          TextButton(
            onPressed: _saving ? null : () => _save(remove: true),
            child: const Text('Remove from CityCalls'),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : () => _save(),
          child: Text(_saving ? 'Saving…' : 'Share code'),
        ),
      ],
    );
  }
}
