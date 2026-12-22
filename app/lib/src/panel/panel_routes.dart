import 'package:go_router/go_router.dart';

import 'board_screen.dart';
import 'checklists_screen.dart';
import 'equipment_screen.dart';
import 'panel_shell.dart';

final panelRoute = StatefulShellRoute.indexedStack(
  builder: (_, _, navigation) => PanelShell(navigation: navigation),
  branches: [
    for (final (path, screen) in const [
      ('/', BoardScreen()),
      ('/equipment', EquipmentScreen()),
      ('/checklists', ChecklistsScreen()),
    ])
      StatefulShellBranch(
        routes: [GoRoute(path: path, builder: (_, _) => screen)],
      ),
  ],
);
