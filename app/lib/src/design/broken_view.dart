import 'package:material_ui/material_ui.dart';

import 'palette.dart';
import 'theme.dart';

/// Replaces the empty grey box a published build shows when a view fails.
class BrokenView extends StatelessWidget {
  const BrokenView({super.key});

  static void install() => ErrorWidget.builder = (_) => const BrokenView();

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.maybeOf(context);
    final canClose = navigator?.canPop() ?? false;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (_, area) {
          if (area.maxWidth < 220 || area.maxHeight < 200) {
            return const ColoredBox(
              color: Palette.tag,
              child: Center(
                child: Icon(Icons.priority_high_sharp, color: Palette.tagInk),
              ),
            );
          }
          return Center(
            child: ColoredBox(
              color: Palette.tag,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SizedBox(
                  width: 300,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [
                      Text(
                        'This part could not be shown',
                        style: archivo(
                          21,
                          weight: 760,
                          height: 1.2,
                          color: Palette.tagInk,
                        ).copyWith(decoration: TextDecoration.none),
                      ),
                      Text(
                        canClose
                            ? 'Nothing you saved was lost. Close it and try again.'
                            : 'Nothing you saved was lost. Open the application again.',
                        style: archivo(
                          15,
                          color: Palette.tagInk,
                        ).copyWith(decoration: TextDecoration.none),
                      ),
                      if (canClose)
                        Theme(
                          data: onTagTheme,
                          child: FilledButton(
                            onPressed: navigator!.pop,
                            child: const Text('Close'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
