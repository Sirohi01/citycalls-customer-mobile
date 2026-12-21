import 'dart:math';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../models/booking_models.dart';
import '../../models/customer_models.dart' show visibleLandmark;
import '../../providers/booking_providers.dart';
import '../../providers/customer_providers.dart';
import '../../providers/service_request_providers.dart';
import '../../storefront/pricing.dart';
import '../../storefront/store_layout.dart' show CheckoutOptions;
import '../../storefront/store_providers.dart';
import '../main_shell.dart';
import 'address_select_screen.dart' show addressIsComplete;
import 'booking_review_editor.dart';
import 'booking_success_screen.dart';

// Per docs/rohit/05-customer-app-screen-list.md "Booking" — Booking Review & Confirm.
class BookingReviewScreen extends ConsumerStatefulWidget {
  final BookingDraft draft;
  const BookingReviewScreen({super.key, required this.draft});

  @override
  ConsumerState<BookingReviewScreen> createState() =>
      _BookingReviewScreenState();
}

class _BookingReviewScreenState extends ConsumerState<BookingReviewScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _quote;

  // Pay now (Razorpay) or after the service — only for fixed prices.
  bool? _payNowChoice;
  Razorpay? _razorpay;
  String? _pendingOrderId;
  bool _checkingPayment = false;
  bool _pricingLoading = true;
  int _quoteVersion = 0;
  late BookingDraft _draft;
  Future<void> _loadQuote() async {
    final version = ++_quoteVersion;
    setState(() {
      _pricingLoading = true;
      _quote = null;
      _error = null;
    });
    try {
      final quote = await ref.read(bookingRepositoryProvider).quote(_draft);
      if (mounted && version == _quoteVersion) setState(() => _quote = quote);
    } catch (e) {
      if (mounted && version == _quoteVersion) {
        final body = e is DioException ? e.response?.data : null;
        setState(
          () => _error = body is Map && body['message'] is String
              ? body['message'] as String
              : 'Could not load the current price. Try refreshing the price.',
        );
      }
    } finally {
      if (mounted && version == _quoteVersion) {
        setState(() => _pricingLoading = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _draft = widget.draft;
    _loadQuote();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _razorpay?.clear();
    super.dispose();
  }

  // Back from a UPI app: the payment callback may never arrive, so ask.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _pendingOrderId == null) return;
    final orderId = _pendingOrderId!;
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted && !_finished && _pendingOrderId == orderId) {
        _checkPayment(orderId);
      }
    });
  }

  /// Whether this booking will be paid online now, per the admin's options.
  bool _payNow(CheckoutOptions options) {
    if (!_draft.prepayable) return false;
    if (!options.payAfterService) return true;
    if (!options.onlinePayment) return false;
    return _payNowChoice ?? true;
  }

  double get _quotedTotal => (_quote!['total'] as num).toDouble();

  bool _finished = false;

  void _goToSuccess(String number, {double? paid}) {
    if (_finished) return;
    _finished = true;
    _pendingOrderId = null;
    ref.invalidate(myServiceRequestsProvider);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) =>
            BookingSuccessScreen(requestNumber: number, paidOnline: paid),
      ),
      (route) => false,
    );
  }

  Future<void> _showPaidForReview(String? message) async {
    if (_finished) return;
    _finished = true;
    _pendingOrderId = null;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.verified_rounded,
          color: Color(0xFF16A34A),
          size: 40,
        ),
        title: const Text('Payment received'),
        content: Text(
          message ?? 'Our team will confirm your booking shortly — please do not pay again.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    ref.invalidate(myServiceRequestsProvider);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainShell()),
      (route) => false,
    );
  }

  /// The order's outcome after a closed sheet or an app switch.
  Future<void> _checkPayment(String orderId) async {
    if (_checkingPayment) return;
    _checkingPayment = true;
    try {
      final result = await ref
          .read(bookingRepositoryProvider)
          .checkoutStatus(orderId);
      if (!mounted) return;
      if (result.booked) {
        _pendingOrderId = null;
        _goToSuccess(result.number ?? '', paid: _quotedTotal);
      } else if (result.inReview) {
        await _showPaidForReview(result.message);
      }
    } catch (_) {
      // Still unknown; the server also reconciles on its own.
    } finally {
      _checkingPayment = false;
    }
  }

  Future<void> _onPaid(PaymentSuccessResponse response) async {
    final orderId = response.orderId ?? _pendingOrderId ?? '';
    try {
      final result = await ref
          .read(bookingRepositoryProvider)
          .confirmCheckout(
            orderId: orderId,
            paymentId: response.paymentId ?? '',
            signature: response.signature ?? '',
          );
      if (!mounted) return;
      if (result.booked) {
        _pendingOrderId = null;
        _goToSuccess(result.number ?? '', paid: _quotedTotal);
      } else if (result.inReview) {
        await _showPaidForReview(result.message);
      } else {
        await _waitForPayment(orderId);
      }
    } catch (_) {
      if (mounted) await _waitForPayment(orderId);
    }
  }

  /// Razorpay says paid but the server has not confirmed it yet: keep the
  /// button busy and ask again a few times instead of inviting a second payment.
  Future<void> _waitForPayment(String orderId) async {
    setState(() {
      _submitting = true;
      _error = 'Confirming your payment — please do not pay again.';
    });
    for (var i = 0; i < 6 && mounted && !_finished; i++) {
      await Future<void>.delayed(const Duration(seconds: 3));
      if (!mounted || _finished) return;
      await _checkPayment(orderId);
    }
    if (mounted && !_finished) {
      setState(() {
        _submitting = false;
        _error = 'Your payment is still being confirmed. We will notify you once the booking is made — please do not pay again.';
      });
    }
  }

  /// Pay now: the server prices the booking and opens a Razorpay order; the
  /// booking is created once the payment is verified.
  /// Never books to an address without a house / flat number (e.g. one
  /// taken from the current location): opens it to be completed first.
  Future<bool> _addressReady() async {
    final address = _draft.address;
    if (address == null || addressIsComplete(address)) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Add your house / flat number to continue.'),
      ),
    );
    await _edit(BookingReviewField.address);
    final updated = _draft.address;
    return mounted && updated != null && addressIsComplete(updated);
  }

  Future<void> _payAndBook() async {
    if (_submitting || _pricingLoading || _quote == null || _slotNeedsReview) {
      return;
    }
    if (!await _addressReady()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    // The Razorpay sheet's own callbacks release the button once it opens.
    var sheetOpened = false;
    try {
      final profile = await ref.read(myProfileProvider.future);
      final checkout = await ref
          .read(bookingRepositoryProvider)
          .startCheckout(
            _draft,
            profile.id,
            expectedTotal: _quotedTotal,
            bookingAttemptId: _attemptId ??= _newAttemptId(),
          );
      if (!mounted) return;
      if (checkout.booked) {
        _goToSuccess(checkout.number ?? '', paid: _quotedTotal);
        return;
      }
      _pendingOrderId = checkout.orderId;
      _razorpay?.clear();
      _razorpay = Razorpay()
        ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaid)
        ..on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse response) {
          if (!mounted) return;
          setState(() {
            _submitting = false;
            _error = response.code == Razorpay.PAYMENT_CANCELLED
                ? 'Payment cancelled. Your slot is not booked yet.'
                : response.message ?? 'Payment did not go through. You were not charged twice — try again.';
          });
        })
        ..on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse response) {
          if (!mounted) return;
          setState(() {
            _submitting = false;
            _error =
                'Finish the payment in ${response.walletName ?? 'your wallet'}; we will confirm it here.';
          });
        });
      _razorpay!.open({
        'key': checkout.keyId,
        'order_id': checkout.orderId,
        'amount': checkout.amountPaise,
        'currency': 'INR',
        'name': 'CityCalls',
        'description': checkout.description ?? _draft.serviceName,
        'prefill': {
          if (profile.mobile != null) 'contact': profile.mobile,
          if (profile.email != null) 'email': profile.email,
          'name': profile.name,
        },
        'theme': {'color': '#16A34A'},
        'retry': {'enabled': true, 'max_count': 2},
      });
      sheetOpened = true;
    } on DioException catch (error) {
      if (!mounted) return;
      await _handleBookingError(error);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not open online payment. Please try again.',
        );
      }
    } finally {
      if (mounted && !sheetOpened && !_finished) {
        setState(() => _submitting = false);
      }
    }
  }

  bool _submitting = false;
  bool _slotNeedsReview = false;
  bool _retryConfirmation = false;
  String? _attemptId;

  String _newAttemptId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  String? _error;

  Future<void> _edit(BookingReviewField field) async {
    if (_submitting || _retryConfirmation) return;
    final updated = await editBookingDetails(context, _draft, field);
    if (!mounted || updated == null) return;
    final addressChanged = updated.address != _draft.address;
    setState(() {
      _draft = updated;
      _error = null;
      if (addressChanged ||
          field == BookingReviewField.date ||
          field == BookingReviewField.time) {
        _slotNeedsReview = false;
      }
    });
    if (addressChanged) await _loadQuote();
  }

  Future<void> _confirm() async {
    if (_submitting || _pricingLoading || _quote == null || _slotNeedsReview) {
      return;
    }
    if (!await _addressReady()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final customerId = (await ref.read(myProfileProvider.future)).id;
      final result = await ref
          .read(bookingRepositoryProvider)
          .createServiceRequest(
            _draft,
            customerId,
            expectedTotal: (_quote!['total'] as num).toDouble(),
            bookingAttemptId: _attemptId ??= _newAttemptId(),
          );
      if (!mounted) return;
      _goToSuccess(result['number'] as String);
    } on DioException catch (error) {
      if (!mounted) return;
      await _handleBookingError(error);
    } catch (_) {
      if (mounted) {
        setState(() {
          _retryConfirmation = _attemptId != null;
          _error =
              'Booking could not be confirmed. Try again from this screen.';
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleBookingError(DioException error) async {
    final body = error.response?.data;
    final details = body is Map ? body['errors'] : null;
    final code = details is List && details.isNotEmpty && details.first is Map
        ? (details.first as Map)['code']
        : null;
    setState(
      () => _retryConfirmation =
          error.response == null || (error.response?.statusCode ?? 0) >= 500,
    );
    if (code == 'PRICE_CHANGED') {
      await _loadQuote();
      if (mounted && _quote != null) {
        setState(
          () => _error =
              'The price changed. Review the new total and confirm again.',
        );
      }
    } else if (const {
      'SLOT_FULL',
      'SLOT_PAST',
      'SLOT_OUTSIDE_HOURS',
      'SLOT_DAY_CLOSED',
      'INVALID_SLOT',
      'PAST_DATE',
    }.contains(code)) {
      setState(() {
        _submitting = false;
        _slotNeedsReview = true;
      });
      await _edit(
        code == 'PAST_DATE' || code == 'SLOT_DAY_CLOSED'
            ? BookingReviewField.date
            : BookingReviewField.time,
      );
      if (mounted && _slotNeedsReview) {
        setState(
          () => _error = 'Choose an available appointment time to continue.',
        );
      }
    } else {
      setState(
        () => _error = body is Map && body['message'] is String
            ? body['message'] as String
            : 'Booking confirmation is pending. Retry to check the same booking.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final address = draft.address!;
    final checkout = ref.watch(checkoutOptionsProvider);
    final payNow = _payNow(checkout) && _quote != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      body: Stack(
        children: [
          // Background Gradient matching the UI
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 350,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFE8F6EC),
                    Color(0xFFF2F8F3),
                    Color(0xFFF6F7F9),
                  ],
                  stops: [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- Custom Header ---
                Padding(
                  padding: const EdgeInsets.only(
                    top: 16,
                    left: 20,
                    right: 20,
                    bottom: 8,
                  ),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade200),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.02),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back,
                            color: Color(0xFF16A34A),
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Flexible(
                        child: Text(
                          'Review & Confirm',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // --- Title and Progress ---
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 14,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Review your booking',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          Text(
                            'Step ${draft.stepNumber(5)} of ${draft.totalSteps}',
                            style: const TextStyle(
                              color: Color(0xFF16A34A),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Progress Bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: 1.0,
                          minHeight: 5,
                          backgroundColor: Colors.grey.shade200,
                          valueColor: const AlwaysStoppedAnimation(
                            Color(0xFF16A34A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView(
                            children: [
                              _section(
                                context,
                                Icons.build_outlined,
                                'Service',
                                [
                                  draft.serviceName,
                                  if (draft.optionLabel != null)
                                    draft.optionLabel!,
                                  if (draft.pricingMode == 'ESTIMATE' &&
                                      draft.quantity > 1)
                                    '${draft.quantity} ${draft.applianceLabel ?? 'appliances'}',
                                ].join(' · '),
                              ),
                              _billCard(draft),
                              if (draft.prepayable && _quote != null)
                                _paymentChoice(checkout),
                              _section(
                                context,
                                Icons.location_on,
                                'Address',
                                [
                                      address.label,
                                      address.line1,
                                      address.line2,
                                      visibleLandmark(address.landmark),
                                      address.city,
                                      address.state,
                                      address.pinCode,
                                    ]
                                    .where(
                                      (value) =>
                                          value != null && value.isNotEmpty,
                                    )
                                    .join(', '),
                                onEdit: _submitting || _retryConfirmation
                                    ? null
                                    : () => _edit(BookingReviewField.address),
                              ),
                              if (draft.hasProductStep ||
                                  draft.symptoms.isNotEmpty)
                                _section(
                                  context,
                                  Icons.report_gmailerrorred_outlined,
                                  'Symptoms',
                                  draft.symptoms.isEmpty
                                      ? 'None selected'
                                      : draft.symptoms.join(', '),
                                  onEdit: _submitting || _retryConfirmation
                                      ? null
                                      : () =>
                                            _edit(BookingReviewField.symptoms),
                                ),
                              _section(
                                context,
                                Icons.notes_outlined,
                                'Notes',
                                draft.notes?.isNotEmpty == true
                                    ? draft.notes!
                                    : 'No notes',
                                onEdit: _submitting || _retryConfirmation
                                    ? null
                                    : () => _edit(BookingReviewField.notes),
                              ),
                              if (draft.hasPhotoStep ||
                                  draft.imageUrls.isNotEmpty)
                                _section(
                                  context,
                                  Icons.photo_library_outlined,
                                  'Photos attached',
                                  '${draft.imageUrls.length} photo(s)',
                                  onEdit: _submitting || _retryConfirmation
                                      ? null
                                      : () => _edit(BookingReviewField.photos),
                                ),
                              _section(
                                context,
                                Icons.calendar_today_outlined,
                                'Preferred date',
                                draft.scheduledDate == null
                                    ? '—'
                                    : MaterialLocalizations.of(
                                        context,
                                      ).formatCompactDate(draft.scheduledDate!),
                                onEdit: _submitting || _retryConfirmation
                                    ? null
                                    : () => _edit(BookingReviewField.date),
                              ),
                              _section(
                                context,
                                Icons.schedule,
                                'Preferred time',
                                draft.scheduledSlot ?? '—',
                                onEdit: _submitting || _retryConfirmation
                                    ? null
                                    : () => _edit(BookingReviewField.time),
                              ),

                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              _error!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ),

                        if (_quote == null && !_pricingLoading)
                          TextButton.icon(
                            onPressed: _loadQuote,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Refresh price'),
                          ),

                        // Confirm Button
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 20),
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed:
                                _submitting ||
                                    _pricingLoading ||
                                    _quote == null ||
                                    _slotNeedsReview
                                ? null
                                : payNow
                                ? _payAndBook
                                : _confirm,
                            icon: _submitting
                                ? const SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    payNow
                                        ? Icons.lock_outline_rounded
                                        : Icons.check_circle_outline,
                                    size: 20,
                                  ),
                            label: Text(
                              _submitting
                                  ? (payNow
                                        ? 'Opening payment...'
                                        : 'Submitting...')
                                  : _retryConfirmation
                                  ? 'Retry confirmation'
                                  : payNow
                                  ? 'Pay ${formatRupees(_quotedTotal)} & book'
                                  : 'Confirm Booking',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Blinkit-style bill: what is booked, GST, round-off and the total to pay.
  Widget _billCard(BookingDraft draft) {
    final quote = _quote;
    const muted = Color(0xFF64748B);
    const green = Color(0xFF16A34A);
    final items = quote?['items'] is List
        ? (quote!['items'] as List).whereType<Map>().toList()
        : const <Map>[];
    final tax = quote?['taxBreakup'] is Map
        ? (quote!['taxBreakup'] as Map).values.whereType<num>().fold<double>(
            0,
            (sum, value) => sum + value.toDouble(),
          )
        : 0.0;
    final roundOff = (quote?['roundOff'] as num?)?.toDouble() ?? 0;
    final unit = (quote?['unitPrice'] as num?)?.toDouble() ?? draft.unitPrice;

    Widget row(
      String label,
      String value, {
      bool strong = false,
      Color? color,
      String? note,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: strong ? 15 : 13,
                    fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
                    color: strong ? Colors.black87 : const Color(0xFF334155),
                  ),
                ),
                if (note != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      note,
                      style: const TextStyle(fontSize: 11, color: muted),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: strong ? 16 : 13,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              color: color ?? Colors.black87,
            ),
          ),
        ],
      ),
    );

    final lines = <Widget>[];
    if (draft.pricingMode == 'HOURLY') {
      lines.add(
        row(
          'Hourly plan',
          formatRupees(
            (quote?['subtotal'] as num?)?.toDouble() ??
                unit * draft.hours * draft.helpers,
          ),
          note:
              '${formatRupees(unit)} × ${draft.hours} hours × ${draft.helpers} '
              '${draft.helpers == 1 ? 'helper' : 'helpers'}',
        ),
      );
    } else if (items.isNotEmpty) {
      for (final item in items) {
        final qty = (item['qty'] as num?)?.toInt() ?? 1;
        final price = (item['unitPrice'] as num?)?.toDouble() ?? 0;
        final lineTotal =
            (item['lineTotal'] as num?)?.toDouble() ?? price * qty;
        lines.add(
          row(
            draft.pricingMode == 'ESTIMATE'
                ? 'Service charge'
                : [draft.serviceName, ?draft.optionLabel].join(' · '),
            formatRupees(lineTotal),
            note: qty > 1 ? '$qty × ${formatRupees(price)}' : null,
          ),
        );
      }
    } else if (quote != null) {
      lines.add(
        row(
          draft.pricingMode == 'ESTIMATE'
              ? 'Service charge${draft.quantity > 1 ? ' × ${draft.quantity}' : ''}'
              : draft.optionLabel ?? draft.serviceName,
          formatRupees(
            ((quote['subtotal'] ?? quote['total']) as num).toDouble(),
          ),
        ),
      );
    }
    if (tax > 0) {
      final split = quote!['taxBreakup'] as Map;
      final igst = ((split['igst'] as num?) ?? 0) > 0;
      lines.add(
        row(
          'GST',
          '+${formatRupees(tax)}',
          note: igst ? 'IGST' : 'CGST + SGST',
        ),
      );
    }
    if (roundOff.abs() >= 0.01) {
      lines.add(
        row('Round off', '${roundOff > 0 ? '+' : ''}${formatRupees(roundOff)}'),
      );
    }
    lines.add(row('Visiting charge', 'FREE', color: green));

    final totalText = _pricingLoading
        ? 'Calculating…'
        : quote == null
        ? 'Price unavailable'
        : formatRupees((quote['total'] as num).toDouble());

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.receipt_long_rounded, size: 18, color: green),
              SizedBox(width: 8),
              Text(
                'Bill details',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_pricingLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(minHeight: 3, color: green),
            )
          else
            ...lines,
          const Divider(height: 18),
          row(
            draft.pricingMode == 'ESTIMATE' ? 'To pay after service' : 'To pay',
            totalText,
            strong: true,
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.verified_outlined, size: 16, color: green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    switch (draft.pricingMode) {
                      'ESTIMATE' => 'Service charge only. If parts are needed, the technician shares the price first — nothing is added without your approval.',
                      'HOURLY' => 'Covers the booked hours and helpers. Extra work needs a separate approved estimate.',
                      _ =>
                        'Fixed price · no visiting charge · no hidden costs.',
                    },
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF166534),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Pay now with Razorpay or after the service, as the admin allows.
  Widget _paymentChoice(CheckoutOptions options) {
    final payNow = _payNow(options);
    final both = options.onlinePayment && options.payAfterService;
    Widget tile({
      required bool selected,
      required IconData icon,
      required String title,
      required String subtitle,
      VoidCallback? onTap,
    }) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF0FDF4) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF16A34A) : Colors.grey.shade200,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF16A34A), size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            if (both)
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected
                    ? const Color(0xFF16A34A)
                    : Colors.grey.shade400,
              ),
          ],
        ),
      ),
    );

    final locked = _submitting;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(2, 4, 2, 8),
            child: Text(
              'Payment',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
          ),
          if (options.onlinePayment)
            tile(
              selected: payNow,
              icon: Icons.bolt_rounded,
              title: 'Pay now',
              subtitle: 'UPI, cards, netbanking · secured by Razorpay',
              onTap: both && !locked
                  ? () => setState(() => _payNowChoice = true)
                  : null,
            ),
          if (both) const SizedBox(height: 8),
          if (options.payAfterService)
            tile(
              selected: !payNow,
              icon: Icons.handshake_outlined,
              title: 'Pay after service',
              subtitle: 'Pay once the work is done',
              onTap: both && !locked
                  ? () => setState(() => _payNowChoice = false)
                  : null,
            ),
        ],
      ),
    );
  }

  Widget _section(
    BuildContext context,
    IconData icon,
    String label,
    String value, {
    VoidCallback? onEdit,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: const Color(0xFF16A34A)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          if (onEdit != null)
            IconButton(
              tooltip: 'Edit $label',
              onPressed: onEdit,
              icon: const Icon(
                Icons.edit_outlined,
                color: Color(0xFF16A34A),
                size: 19,
              ),
            ),
        ],
      ),
    );
  }
}
