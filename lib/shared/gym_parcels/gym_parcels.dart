// Shop orders collected at a gym (fitflex-functions docs/gym-parcels.md): what
// the gym's desk, the buyer and the seller read from the server. The gym is
// never sent the buyer's code, phone number or full name.
import 'package:flutter/widgets.dart';

import '../api_client.dart';
import '../api_error_message.dart';
import '../i18n.dart';

/// "2 × Shaker, Blue" for each item of a parcel.
List<String> _itemLines(Object? items) => [
  for (final i in (items as List? ?? const []).whereType<Map>())
    [
      '${i['qty'] ?? 1} × ${i['name'] ?? '?'}',
      if (i['variant'] case final v? when '$v'.isNotEmpty) '$v',
    ].join(', '),
];

/// One seller's part of an order, as the gym sees it.
class Parcel {
  Parcel.fromJson(Map<String, dynamic> j)
    : id = '${j['id']}',
      orderRef = '${j['orderRef'] ?? ''}',
      memberName = j['memberName'] as String?,
      sellerName = j['sellerName'] as String?,
      items = _itemLines(j['items']),
      onTheWay = j['stage'] == 'on_the_way',
      receivedAt = DateTime.tryParse('${j['receivedAt']}')?.toLocal(),
      receivedBy = j['receivedBy'] as String?,
      goesBack = j['handOver'] == false,
      problem = (j['problem'] as Map?)?['reason'] as String?,
      collectedAt = DateTime.tryParse('${j['collectedAt']}')?.toLocal(),
      handedBy = j['handedBy'] as String?,
      noCodeReason = j['proof'] == 'phone'
          ? '${j['noCodeReason'] ?? 'other'}'
          : null,
      collectorName = j['collectorName'] as String?;

  final String id;
  final String orderRef;

  /// First name and initial ("Neema S.").
  final String? memberName;
  final String? sellerName;
  final List<String> items;

  /// Not here yet: the seller has sent it.
  final bool onTheWay;
  final DateTime? receivedAt;
  final String? receivedBy;

  /// Cancelled or refunded while it was here: it goes back to the seller.
  final bool goesBack;
  final String? problem;
  final DateTime? collectedAt;
  final String? handedBy;

  /// Why it was handed over without the code; null when the code was used.
  final String? noCodeReason;

  /// Someone else collected it, with the buyer's code.
  final String? collectorName;
}

List<Parcel> _parcels(Object? list) => [
  for (final p in (list as List? ?? const []).whereType<Map>())
    Parcel.fromJson(p.cast()),
];

class ParcelDesk {
  ParcelDesk.fromJson(Map<String, dynamic> j)
    : gymName = '${(j['gym'] as Map?)?['name'] ?? ''}',
      accepts = j['accepts'] == true,
      canChange = j['canChange'] == true,
      atGym = _parcels(j['atGym']),
      coming = _parcels(j['coming']),
      collected = _parcels(j['collected']);

  final String gymName;

  /// The gym holds parcels for members. [canChange]: this person may say so.
  final bool accepts;
  final bool canChange;
  final List<Parcel> atGym;
  final List<Parcel> coming;
  final List<Parcel> collected;

  bool get used =>
      accepts || atGym.isNotEmpty || coming.isNotEmpty || collected.isNotEmpty;
}

/// Whose parcel it is, once the code (or order number and phone) fits.
class ParcelMatch {
  ParcelMatch.fromJson(Map<String, dynamic> j)
    : byCode = j['proof'] == 'code',
      orderRef = '${j['orderRef'] ?? ''}',
      memberName = j['memberName'] as String?,
      parcels = _parcels(j['parcels']),
      stillComing = (j['stillComing'] as num?)?.toInt() ?? 0;

  final bool byCode;
  final String orderRef;
  final String? memberName;
  final List<Parcel> parcels;

  /// Parts of the same order that are not at the gym yet.
  final int stillComing;
}

/// The buyer's side of an order a gym holds; null for every other order.
class OrderPickup {
  OrderPickup._(Map<String, dynamic> j)
    : gymName = (j['gym'] as Map?)?['name'] as String?,
      gymLocation = (j['gym'] as Map?)?['location'] as String?,
      code = switch (j['code']) {
        final String c when c.length == 6 => c,
        _ => null,
      },
      parcels = [
        for (final p in (j['parcels'] as List? ?? const []).whereType<Map>())
          (
            items: _itemLines(p['items']).join(', '),
            status: '${p['status']}',
            collectorName: p['collectorName'] as String?,
          ),
      ];

  static OrderPickup? of(Map<dynamic, dynamic> order) =>
      switch (order['pickup']) {
        final Map<dynamic, dynamic> p => OrderPickup._(p.cast()),
        _ => null,
      };

  final String? gymName;
  final String? gymLocation;

  /// Six digits for the front desk, while a parcel waits at the gym.
  final String? code;
  final List<({String items, String status, String? collectorName})> parcels;
}

const parcelNoCodeReasons = ['phone_off', 'no_phone', 'other'];
const parcelProblems = ['wrong_item', 'damaged', 'missing', 'other'];

/// A text with its `{name}` parts filled in.
String parcelText(
  BuildContext context,
  String key, [
  Map<String, Object> parts = const {},
]) {
  var text = context.tr('parcels.$key');
  parts.forEach((k, v) => text = text.replaceAll('{$k}', '$v'));
  return text;
}

const _errors = {
  'wrong_code',
  'no_match',
  'use_order_number',
  'order_cancelled',
  'parcel_not_found',
  'parcel_not_here',
  'seller_not_accepted',
  'code_needed_for_other',
  'feature_disabled',
};

/// What a refusal at the desk means, and what to do next.
String parcelError(FFLocale locale, Object error) {
  if (error is! ApiException) return errorMessage(locale, error);
  final body = error.body is Map ? error.body as Map : const {};
  final code = error.code;
  if (code == 'too_many_tries') {
    final seconds = (body['retryAfterSeconds'] as num?)?.toInt() ?? 60;
    return locale
        .t('parcels.err.too_many_tries')
        .replaceAll('{minutes}', '${(seconds / 60).ceil().clamp(1, 60)}');
  }
  if (code == 'invalid_field') {
    final field = '${body['field']}';
    if (const {'code', 'phone', 'orderRef', 'collectorName'}.contains(field)) {
      return locale.t('parcels.err.$field');
    }
  }
  return _errors.contains(code)
      ? locale.t('parcels.err.$code')
      : errorMessage(locale, error);
}
