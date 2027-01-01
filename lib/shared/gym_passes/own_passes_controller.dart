import 'package:flutter/foundation.dart';

import '../api_client.dart';
import 'gym_pass.dart';
import 'gym_passes_flag.dart';

/// The passes an owner set for one gym, while its rate card is open.
///
/// A gym that exists ([gymId]) saves each pass as the owner finishes it, the
/// way the portal does. A gym still being added has no id to save under: its
/// passes wait here and [createAll] sends them once the gym is saved.
class OwnPassesController extends ChangeNotifier {
  OwnPassesController({this.gymId});

  final String? gymId;
  List<GymPassPlan> _plans = const [];
  bool loading = false;
  bool failed = false;

  /// Off in this build, or the server answered 404 `feature_disabled`: the
  /// rate card is the day, week and month it always was.
  bool unavailable = !gymCustomPassesEnabled;
  bool _disposed = false;

  /// Shortest first, and one person before a couple before a group.
  List<GymPassPlan> get plans => _plans;
  set plans(List<GymPassPlan> v) => _plans = [...v]..sort(compareGymPassPlans);

  /// Whether members have anything to buy when the gym sells only these.
  bool get anyOnSale => _plans.any((p) => p.onSale);

  /// The list was read (or needs no reading), so "none on sale" is a fact.
  bool get known => !loading && !failed && !unavailable;

  Future<void> load(ApiClient api) async {
    if (gymId == null || unavailable) return;
    loading = true;
    failed = false;
    _changed();
    try {
      final raw = await api.ownerPassPlans(gymId!);
      plans = [for (final p in raw) ?GymPassPlan.fromJson(p)];
    } catch (e) {
      if (isGymPassesUnavailable(e)) {
        unavailable = true;
      } else {
        failed = true;
      }
    }
    loading = false;
    _changed();
  }

  /// Adds [plan], or puts it in place of [prior]. Throws what the server
  /// answered when it refuses; nothing changes here then.
  Future<void> save(
    ApiClient api,
    GymPassPlan plan, {
    GymPassPlan? prior,
  }) async {
    var saved = plan;
    final gym = gymId;
    if (gym != null) {
      if (prior == null) {
        saved = _read(await api.ownerCreatePassPlan(gym, _body(plan)), plan);
      } else {
        saved = _read(
          await api.ownerUpdatePassPlan(gym, prior.id, plan.toInput()),
          plan,
        );
        if (prior.onSale != plan.onSale) {
          // The pass itself is saved by now: show it even if this part fails.
          _replace(prior, saved.withStatus(prior.status));
          saved = _read(
            await api.ownerSetPassPlanOnSale(gym, prior.id, plan.onSale),
            plan,
          );
        }
      }
    }
    _replace(prior, saved);
  }

  /// Takes a pass off a gym that is not saved yet. A saved pass is never
  /// deleted (people hold it): it is taken off sale instead.
  void removeDraft(GymPassPlan plan) {
    assert(gymId == null);
    _replace(plan, null);
  }

  void _replace(GymPassPlan? prior, GymPassPlan? next) {
    plans = [
      for (final p in _plans)
        // A saved pass by its id: the list may hold a newer copy of it.
        if (prior == null ||
            (prior.id.isEmpty ? !identical(p, prior) : p.id != prior.id))
          p,
      ?next,
    ];
    _changed();
  }

  static GymPassPlan _read(Map<String, dynamic> answer, GymPassPlan sent) =>
      GymPassPlan.fromJson(answer['plan']) ?? sent;

  static Map<String, dynamic> _body(GymPassPlan plan) => {
    ...plan.toInput(),
    'status': plan.status,
  };

  /// Saves the passes prepared for a gym that now exists. Returns how many
  /// could not be saved: the gym itself is saved, so this never throws.
  static Future<int> createAll(
    ApiClient api,
    String gymId,
    List<GymPassPlan> plans,
  ) async {
    var failures = 0;
    for (final plan in plans) {
      try {
        await api.ownerCreatePassPlan(gymId, _body(plan));
      } catch (_) {
        failures++;
      }
    }
    return failures;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
