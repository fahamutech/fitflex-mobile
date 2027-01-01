import 'package:flutter/foundation.dart';

/// Build-time switch for the gym owner's book of money in and out
/// (fitflex-functions docs/gym-cash-book.md).
/// Off by default: `--dart-define=GYM_CASH_BOOK=true` turns it on. The server
/// has its own switch of the same name; with it off the page says it is not
/// available. This switch can never override the server.
const bool kGymCashBook = bool.fromEnvironment('GYM_CASH_BOOK');

bool? _debugOverride;

/// Whether an owner's Home shows the Expenses tile in this build.
bool get gymCashBookEnabled => _debugOverride ?? kGymCashBook;

/// Lets widget tests render both sides of the flag. Pass null to go back to
/// the build-time value.
@visibleForTesting
set debugGymCashBookOverride(bool? value) => _debugOverride = value;
