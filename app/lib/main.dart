import 'src/app_kind.dart';
import 'src/phone/phone_routes.dart';
import 'src/start.dart';

Future<void> main() =>
    start(AppKind.technician, phoneRoute, overrides: phoneOverrides);
