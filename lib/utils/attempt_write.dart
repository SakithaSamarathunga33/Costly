import 'package:flutter/material.dart';

import 'top_toast.dart';

/// Runs a provider write for a screen that has no error state of its own.
/// False when it failed, after showing [failure]. That toast replaces the
/// general one `committed` raised, so the user learns what didn't happen.
Future<bool> attemptWrite(
  BuildContext context,
  Future<void> Function() write, {
  required String failure,
}) async {
  try {
    await write();
    return true;
  } catch (e) {
    debugPrint('$failure: $e');
    if (context.mounted) showTopToast(context, failure, isError: true);
    return false;
  }
}
