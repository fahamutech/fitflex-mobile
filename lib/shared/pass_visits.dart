// A FitFlex Pass that opens every gym level (server switch PASS_ALL_GYMS). The
// server says how many times a pass still opens each level; the app only shows
// it. A member never sees how a visit is counted, only "Luxury 2 times, or
// Standard 16 times". None of this appears until the server sends it.
import 'models.dart';
import 'pass_gyms.dart';

/// Visits left at one gym level.
class PassLevelLeft {
  const PassLevelLeft({
    required this.level,
    required this.left,
    required this.max,
    this.listed = true,
    this.after = const {},
  });

  final String level;
  final int left;

  /// What a fresh pass gives at this level.
  final int max;

  /// False for a gym dearer than any level: shown on that gym only.
  final bool listed;

  /// What each level is left with once one visit is made at this level.
  final Map<String, int> after;
}

/// A higher level that loses a visit when one is made somewhere lower.
class PassLevelDrop {
  const PassLevelDrop({
    required this.level,
    required this.from,
    required this.to,
  });

  final String level;
  final int from;
  final int to;

  static PassLevelDrop? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final level = raw['level'];
    final from = raw['from'];
    final to = raw['to'];
    if (level is! String || from is! num || to is! num) return null;
    return PassLevelDrop(level: level, from: from.toInt(), to: to.toInt());
  }

  /// The highest level in a server's `drops`, or null when there is none.
  static PassLevelDrop? highestOf(Object? raw) => raw is List
      ? _highest(raw.map(PassLevelDrop.fromJson).whereType<PassLevelDrop>())
      : null;
}

PassLevelDrop? _highest(Iterable<PassLevelDrop> drops) {
  PassLevelDrop? top;
  for (final d in drops) {
    if (top == null ||
        passGymTierOrder.indexOf(d.level) >
            passGymTierOrder.indexOf(top.level)) {
      top = d;
    }
  }
  return top;
}

/// `passVisits` on GET /me and in the answer to a scan.
class PassVisits {
  const PassVisits(this.levels);

  final List<PassLevelLeft> levels;

  /// Null when the pass is not an every-gym pass (or the server is older).
  static PassVisits? fromJson(Object? raw) {
    if (raw is! Map || raw['levels'] is! List) return null;
    final levels = [
      for (final l in raw['levels'] as List)
        if (l is Map && l['level'] is String && l['left'] is num)
          PassLevelLeft(
            level: l['level'] as String,
            left: (l['left'] as num).toInt(),
            max: (l['max'] as num?)?.toInt() ?? (l['left'] as num).toInt(),
            listed: l['listed'] != false,
            after: {
              if (l['after'] is Map)
                for (final e in (l['after'] as Map).entries)
                  if (e.value is num) '${e.key}': (e.value as num).toInt(),
            },
          ),
    ];
    return levels.isEmpty ? null : PassVisits(levels);
  }

  PassLevelLeft? at(String? level) =>
      levels.where((l) => l.level == level).firstOrNull;

  /// The four levels a member knows, highest first.
  List<PassLevelLeft> get listed => _highestFirst(
    levels.where((l) => l.listed && passGymTierOrder.contains(l.level)),
  );

  /// The highest level that would lose a visit if one is made at [level], or
  /// null when nothing higher changes.
  PassLevelDrop? dropAt(String? level) {
    final here = at(level);
    if (here == null || here.left == 0) return null;
    final rank = passGymTierOrder.indexOf(here.level);
    if (rank < 0) return null;
    return _highest([
      for (final l in listed)
        if (passGymTierOrder.indexOf(l.level) > rank &&
            (here.after[l.level] ?? l.left) < l.left)
          PassLevelDrop(level: l.level, from: l.left, to: here.after[l.level]!),
    ]);
  }
}

List<PassLevelLeft> _highestFirst(Iterable<PassLevelLeft> levels) =>
    levels.toList()..sort(
      (a, b) => passGymTierOrder
          .indexOf(b.level)
          .compareTo(passGymTierOrder.indexOf(a.level)),
    );

/// `visitsByLevel` of a pass on sale, highest level first; empty for a pass
/// that is not an every-gym pass.
List<PassLevelLeft> passVisitsByLevel(Object? raw) => _highestFirst([
  if (raw is List)
    for (final l in raw)
      if (l is Map &&
          l['visits'] is num &&
          passGymTierOrder.contains(l['level']))
        PassLevelLeft(
          level: l['level'] as String,
          left: (l['visits'] as num).toInt(),
          max: (l['visits'] as num).toInt(),
        ),
]);

/// The level [gym] counts as on an every-gym pass.
String passLevelOfGym(Gym gym) =>
    (gym.passLevel ?? '').isEmpty ? passGymTierKey(gym.tier) : gym.passLevel!;
