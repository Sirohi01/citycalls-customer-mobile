import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/booking_models.dart';
import '../../models/customer_models.dart' show visibleLandmark;
import '../../providers/booking_providers.dart';
import '../../providers/customer_providers.dart';
import 'address_select_screen.dart';

enum BookingReviewField {
  address('Edit address'),
  symptoms('Edit symptoms'),
  notes('Edit notes'),
  photos('Edit photos'),
  date('Edit preferred date'),
  time('Edit preferred time');

  const BookingReviewField(this.title);
  final String title;
}

Future<BookingDraft?> editBookingDetails(
  BuildContext context,
  BookingDraft draft,
  BookingReviewField field,
) async {
  if (field == BookingReviewField.date) {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final lastDate = DateTime(now.year, now.month, now.day + 6);
    final current = draft.scheduledDate;
    final date = await showDatePicker(
      context: context,
      helpText: field.title,
      initialDate:
          current != null &&
              !current.isBefore(today) &&
              !current.isAfter(lastDate)
          ? current
          : today,
      firstDate: today,
      lastDate: lastDate,
    );
    if (!context.mounted ||
        date == null ||
        DateUtils.isSameDay(date, current)) {
      return null;
    }
    return _showEditor(
      context,
      draft.copyWith(scheduledDate: date),
      BookingReviewField.time,
    );
  }

  final updated = await _showEditor(context, draft, field);
  if (!context.mounted || updated == null) return null;
  if (field == BookingReviewField.address &&
      updated.address?.pinCode != draft.address?.pinCode) {
    return _showEditor(context, updated, BookingReviewField.time);
  }
  return updated;
}

Future<BookingDraft?> _showEditor(
  BuildContext context,
  BookingDraft draft,
  BookingReviewField field,
) => showDialog<BookingDraft>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _BookingDetailsEditor(draft: draft, field: field),
);

class _BookingDetailsEditor extends ConsumerStatefulWidget {
  const _BookingDetailsEditor({required this.draft, required this.field});

  final BookingDraft draft;
  final BookingReviewField field;

  @override
  ConsumerState<_BookingDetailsEditor> createState() =>
      _BookingDetailsEditorState();
}

class _BookingDetailsEditorState extends ConsumerState<_BookingDetailsEditor> {
  final _form = GlobalKey<FormState>();
  late final _address = widget.draft.address!;
  AddressDraft? _selectedAddress;
  String? _selectedAddressId;
  late final _notes = TextEditingController(text: widget.draft.notes);
  late final _symptoms = widget.draft.symptoms.toSet();
  late final _photos = [...widget.draft.imageUrls];
  final _newPhotos = <File>[];
  String? _slot;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (file != null && mounted) {
        setState(() => _newPhotos.add(File(file.path)));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not open your photo gallery.');
      }
    }
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    final draft = widget.draft;
    switch (widget.field) {
      case BookingReviewField.address:
        final chosen = _selectedAddress ?? _address;
        if (!addressIsComplete(chosen)) {
          // No house / flat yet (e.g. booked from the current location):
          // complete it, and update the saved address if it was one.
          final customerId = (await ref.read(myProfileProvider.future)).id;
          if (!mounted) return;
          final fixed = await showAddBookingAddress(
            context,
            customerId,
            prefill: chosen,
            editAddressId: _selectedAddressId,
          );
          if (!mounted || fixed == null) return;
          Navigator.pop(context, draft.copyWith(address: fixed));
          return;
        }
        Navigator.pop(context, draft.copyWith(address: chosen));
        break;
      case BookingReviewField.symptoms:
        final options = ref
            .read(serviceSymptomsProvider(draft.serviceId))
            .valueOrNull;
        if (_symptoms.isEmpty &&
            (options?.isNotEmpty ?? draft.symptoms.isNotEmpty)) {
          setState(() => _error = 'Select at least one symptom.');
          return;
        }
        Navigator.pop(context, draft.copyWith(symptoms: _symptoms.toList()));
        break;
      case BookingReviewField.notes:
        Navigator.pop(context, draft.copyWith(notes: _notes.text.trim()));
        break;
      case BookingReviewField.photos:
        await _savePhotos();
        break;
      case BookingReviewField.time:
        if (_slot == null) {
          setState(() => _error = 'Choose an available time.');
          return;
        }
        Navigator.pop(context, draft.copyWith(scheduledSlot: _slot));
        break;
      case BookingReviewField.date:
        break; // The platform date picker handles this field.
    }
  }

  Future<void> _savePhotos() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_newPhotos.isNotEmpty) {
        final customerId = (await ref.read(myProfileProvider.future)).id;
        if (!mounted) return;
        final repository = ref.read(bookingRepositoryProvider);
        while (_newPhotos.isNotEmpty) {
          final url = await repository.uploadIssueImage(
            customerId,
            _newPhotos.first,
          );
          if (!mounted) return;
          _photos.add(url);
          _newPhotos.removeAt(0);
        }
      }
      if (mounted) {
        Navigator.pop(context, widget.draft.copyWith(imageUrls: [..._photos]));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not upload photos. Try saving again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _addressSummary(AddressDraft address) => [
    address.line1,
    address.line2,
    visibleLandmark(address.landmark),
    address.city,
    address.state,
    address.pinCode,
  ].whereType<String>().where((part) => part.trim().isNotEmpty).join(', ');

  Future<void> _addAddress(String customerId) async {
    final address = await showAddBookingAddress(context, customerId);
    if (!mounted || address == null) return;
    Navigator.pop(context, widget.draft.copyWith(address: address));
  }

  Widget _addressChoices() {
    final profile = ref.watch(myProfileProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            _selectedAddressId == null
                ? Icons.radio_button_checked
                : Icons.radio_button_off,
          ),
          title: const Text('Current booking address'),
          subtitle: Text(_addressSummary(_address)),
          onTap: () => setState(() {
            _selectedAddress = null;
            _selectedAddressId = null;
          }),
        ),
        const Divider(),
        const Text('Saved addresses'),
        ...profile.when(
          loading: () => [const LinearProgressIndicator()],
          error: (_, __) => [
            TextButton(
              onPressed: () => ref.invalidate(myProfileProvider),
              child: const Text('Retry loading saved addresses'),
            ),
          ],
          data: (customer) => [
            if (customer.addresses.isEmpty)
              const Text('No saved addresses yet.'),
            for (final address in customer.addresses)
              if (address.line1?.trim().isNotEmpty == true)
                Builder(
                  builder: (context) {
                    final value = AddressDraft(
                      label: address.label,
                      line1: address.line1!,
                      line2: address.line2,
                      landmark: visibleLandmark(address.landmark),
                      city: address.city,
                      state: address.state,
                      pinCode: address.pinCode,
                      lat: address.lat,
                      lng: address.lng,
                    );
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        _selectedAddressId == address.id
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                      ),
                      title: Text(
                        address.label?.trim().isNotEmpty == true
                            ? address.label!
                            : 'Saved address',
                      ),
                      subtitle: Text(_addressSummary(value)),
                      onTap: () => setState(() {
                        _selectedAddress = value;
                        _selectedAddressId = address.id;
                      }),
                    );
                  },
                ),
            TextButton.icon(
              onPressed: () => _addAddress(customer.id),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Add new address'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _availableTimes() {
    final date = widget.draft.scheduledDate;
    final pin = _address.pinCode;
    if (date == null || !RegExp(r'^\d{6}$').hasMatch(pin)) {
      return const Text('Enter a valid PIN and choose a date to see times.');
    }
    final coverage = bookingBranchProvider((
      serviceId: widget.draft.serviceId,
      pinCode: pin,
    ));
    return ref
        .watch(coverage)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => TextButton(
            onPressed: () => ref.invalidate(coverage),
            child: const Text('Retry address coverage'),
          ),
          data: (result) {
            final branch = result.branchId;
            if (!result.serviceable || branch == null) {
              return Text(
                result.reason ?? 'This service is unavailable at this PIN.',
              );
            }
            final slots = appointmentSlotsProvider((
              branchId: branch,
              date: date,
            ));
            return ref
                .watch(slots)
                .when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => TextButton(
                    onPressed: () => ref.invalidate(slots),
                    child: const Text('Retry available times'),
                  ),
                  data: (result) {
                    final available = result.slots
                        .where((slot) => slot.available)
                        .toList();
                    if (result.dayClosed || available.isEmpty) {
                      return const Text(
                        'No times available. Choose another date.',
                      );
                    }
                    return Wrap(
                      spacing: 8,
                      children: [
                        for (final slot in available)
                          ChoiceChip(
                            label: Text(slot.label),
                            selected: slot.label == _slot,
                            onSelected: (_) => setState(() {
                              _slot = slot.label;
                              _error = null;
                            }),
                          ),
                      ],
                    );
                  },
                );
          },
        );
  }

  Widget _symptomOptions() {
    final provider = serviceSymptomsProvider(widget.draft.serviceId);
    return ref
        .watch(provider)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => TextButton(
            onPressed: () => ref.invalidate(provider),
            child: const Text('Retry loading symptoms'),
          ),
          data: (options) => Wrap(
            spacing: 8,
            children: [
              for (final label in {
                ...options.map((option) => option.label),
                ..._symptoms,
              })
                FilterChip(
                  label: Text(label),
                  selected: _symptoms.contains(label),
                  onSelected: (selected) => setState(() {
                    _error = null;
                    if (selected) {
                      _symptoms.add(label);
                    } else {
                      _symptoms.remove(label);
                    }
                  }),
                ),
            ],
          ),
        );
  }

  List<Widget> _photoFields() => [
    for (var i = 0; i < _photos.length; i++)
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Attached photo ${i + 1}'),
        trailing: IconButton(
          tooltip: 'Remove attached photo ${i + 1}',
          onPressed: _saving ? null : () => setState(() => _photos.removeAt(i)),
          icon: const Icon(Icons.close),
        ),
      ),
    for (var i = 0; i < _newPhotos.length; i++)
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('New photo ${i + 1}'),
        trailing: IconButton(
          tooltip: 'Remove new photo ${i + 1}',
          onPressed: _saving
              ? null
              : () => setState(() => _newPhotos.removeAt(i)),
          icon: const Icon(Icons.close),
        ),
      ),
    TextButton.icon(
      onPressed: _saving ? null : _pickPhoto,
      icon: const Icon(Icons.add_a_photo_outlined),
      label: const Text('Add photo'),
    ),
  ];

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      scrollable: true,
      title: Text(widget.field.title),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...switch (widget.field) {
                BookingReviewField.address => [_addressChoices()],
                BookingReviewField.symptoms => [_symptomOptions()],
                BookingReviewField.notes => [
                  TextFormField(
                    controller: _notes,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                ],
                BookingReviewField.photos => _photoFields(),
                BookingReviewField.time => [_availableTimes()],
                BookingReviewField.date => const <Widget>[],
              },
              if (_error case final message?)
                Text(
                  message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save changes'),
        ),
      ],
    ),
  );
}
