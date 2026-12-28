import 'package:flutter/foundation.dart';

/// Monday to Sunday, as the server names them.
const listedGymDays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

/// The social sites a listing may link to, in the order they are shown.
const listedGymSocials = {
  'instagram': 'Instagram',
  'facebook': 'Facebook',
  'tiktok': 'TikTok',
  'whatsapp': 'WhatsApp',
  'youtube': 'YouTube',
};

/// Where the server serves a listing's photos. Any other address is dropped.
const _photoPath = '/directory/gyms/';

/// A gym FitFlex lists for information only (`GET /directory/gyms`). It is
/// deliberately not a `Gym`: it has no price, tier, plan or pass, so nothing
/// that sells or books a gym can be handed one.
@immutable
class ListedGym {
  const ListedGym({
    required this.id,
    required this.name,
    this.description,
    this.region,
    this.district,
    this.ward,
    this.neighbourhood,
    this.address,
    this.latitude,
    this.longitude,
    this.phone,
    this.email,
    this.website,
    this.socialLinks = const {},
    this.hours,
    this.amenities = const [],
    this.temporarilyClosed = false,
    this.photos = const [],
  });

  final String id;
  final String name;
  final String? description;
  final String? region;
  final String? district;
  final String? ward;
  final String? neighbourhood;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? phone;
  final String? email;
  final Uri? website;
  final Map<String, Uri> socialLinks;

  /// By day (see [listedGymDays]); a day left out is closed. Null: not known.
  final Map<String, ({String open, String close})>? hours;
  final List<String> amenities;
  final bool temporarilyClosed;
  final List<ListedGymPhoto> photos;

  bool get hasCoordinates => latitude != null && longitude != null;

  /// "Njiro, Arusha City": the nearest name people use, then the district.
  String get area => [
    neighbourhood ?? ward,
    district ?? region,
  ].whereType<String>().toSet().join(', ');

  /// Null when it is not a listing this app understands (no id or name).
  static ListedGym? tryParse(Object? json) {
    if (json is! Map || json['kind'] != 'listing') return null;
    final id = _text(json['id']);
    final name = _text(json['name']);
    if (id == null || name == null) return null;
    final area = json['area'] is Map ? json['area'] as Map : const {};
    final at = json['coordinates'] is Map ? json['coordinates'] as Map : null;
    final lat = at?['lat'];
    final lng = at?['lng'];
    final links = json['socialLinks'] is Map
        ? json['socialLinks'] as Map
        : const {};
    final hours = json['operatingHours'];
    return ListedGym(
      id: id,
      name: name,
      description: _text(json['description']),
      region: _text(area['region']),
      district: _text(area['district']),
      ward: _text(area['ward']),
      neighbourhood: _text(area['neighbourhood']),
      address: _text(json['address']),
      latitude: lat is num && lng is num ? lat.toDouble() : null,
      longitude: lat is num && lng is num ? lng.toDouble() : null,
      phone: _text(json['phone']),
      email: _text(json['email']),
      website: _web(json['website'], const {'http', 'https'}),
      socialLinks: {
        for (final site in listedGymSocials.keys)
          site: ?_web(links[site], const {'https'}),
      },
      hours: hours is Map
          ? {for (final day in listedGymDays) day: ?_hours(hours[day])}
          : null,
      amenities: [
        if (json['amenities'] is List)
          for (final a in json['amenities'] as List) ?_text(a),
      ],
      temporarilyClosed: json['temporarilyClosed'] == true,
      photos: [
        if (json['photos'] is List)
          for (final p in json['photos'] as List) ?ListedGymPhoto.tryParse(p),
      ],
    );
  }

  /// Every word typed is in the name, area, address or amenities.
  bool matches(String search) {
    final words = search
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    final text = [
      name,
      neighbourhood,
      ward,
      district,
      region,
      address,
      ...amenities,
    ].whereType<String>().join(' ').toLowerCase();
    return words.every(text.contains);
  }

  /// Google Maps directions to the pin, or to the name and address without
  /// one. The map app knows where the phone is; the app does not send it.
  Uri get directionsUri => Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': hasCoordinates
        ? '$latitude,$longitude'
        : [name, address ?? area].where((s) => s.isNotEmpty).join(', '),
  });
}

/// A photo of a listed gym: paths on the API host.
@immutable
class ListedGymPhoto {
  const ListedGymPhoto({
    required this.small,
    required this.large,
    this.description,
  });

  final String small;
  final String large;
  final String? description;

  static ListedGymPhoto? tryParse(Object? json) {
    if (json is! Map) return null;
    final small = _text(json['small']);
    final large = _text(json['large']);
    if (small == null || large == null) return null;
    if (!small.startsWith(_photoPath) || !large.startsWith(_photoPath)) {
      return null;
    }
    return ListedGymPhoto(
      small: small,
      large: large,
      description: _text(json['description']),
    );
  }

  /// A full address for FFRemoteImage, which draws only photos on the API
  /// host.
  static String url(String apiBase, String path) =>
      '${apiBase.replaceAll(RegExp(r'/+$'), '')}$path';
}

String? _text(Object? v) {
  final s = v is String ? v.trim() : '';
  return s.isEmpty ? null : s;
}

Uri? _web(Object? v, Set<String> schemes) {
  final uri = Uri.tryParse(_text(v) ?? '');
  return uri != null && schemes.contains(uri.scheme) && uri.host.isNotEmpty
      ? uri
      : null;
}

({String open, String close})? _hours(Object? v) {
  if (v is! Map) return null;
  final open = _text(v['open']);
  final close = _text(v['close']);
  return open == null || close == null ? null : (open: open, close: close);
}
