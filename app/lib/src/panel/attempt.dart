import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../app_kind.dart';
import '../session/session_problem.dart';

String failureMessage(Object error) => switch (error) {
  RefusedException(:final message) => message,
  SessionException(:final problem) => problem.message(AppKind.panel),
  _ => SessionProblem.unavailable.message(AppKind.panel),
};

/// Runs a change and tells the person how it ended.
Future<bool> attempt(
  BuildContext context,
  Future<void> Function() change, {
  String? done,
  Future<void> Function()? undo,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  void show(String text, {SnackBarAction? action}) => messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(content: Text(text), action: action, persist: false),
    );

  try {
    await change();
  } on Exception catch (error) {
    show(failureMessage(error));
    return false;
  }
  if (done == null) return true;
  show(
    done,
    action: undo == null
        ? null
        : SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await undo();
              } on Exception catch (error) {
                show(failureMessage(error));
              }
            },
          ),
  );
  return true;
}
