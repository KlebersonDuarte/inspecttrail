import 'src/app_kind.dart';
import 'src/phone/background_sending.dart';
import 'src/phone/phone_routes.dart';
import 'src/start.dart';

Future<void> main() =>
    start(AppKind.technician, phoneRoute, overrides: phoneOverrides);

/// Android runs this when the application is closed.
@pragma('vm:entry-point')
Future<void> sendInBackground() => sendWithoutScreen();
