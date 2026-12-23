import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app_kind.dart';
import '../design/equipment_art.dart';
import '../design/palette.dart';
import '../design/rail.dart';
import '../design/tag.dart';
import '../design/theme.dart';
import '../today.dart';
import 'session.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  int _refusals = 0;

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (_, session) {
      if (session case SignedOut(problem: _?)) setState(() => _refusals++);
    });
    final kind = ref.watch(appKindProvider);
    final wide = MediaQuery.sizeOf(context).width >= 860;

    final tag = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: HangingTag(
        stringLength: wide ? 74 : 38,
        holeRadius: 11,
        trigger: _refusals,
        degrees: 6,
        period: const Duration(milliseconds: 1100),
        child: TagCard(
          cut: 34,
          holeRadius: 11,
          padding: const EdgeInsets.fromLTRB(26, 6, 26, 22),
          child: _SignInForm(kind: kind, showsName: !wide),
        ),
      ),
    );

    return Scaffold(
      body: PaintedWall(
        dado: wide ? 0.27 : 0.2,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const EquipmentScene(),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, area) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: area.maxHeight),
                    child: Column(
                      children: [
                        const Rail.edgeToEdge(height: 14),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                          child: wide
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _Wordmark(kind: kind),
                                    const SizedBox(width: 72),
                                    Flexible(child: tag),
                                  ],
                                )
                              : tag,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.kind});

  final AppKind kind;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return SizedBox(
      width: 400,
      child: Padding(
        padding: const EdgeInsets.only(top: 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Inspect\nTrail',
              semanticsLabel: 'InspectTrail',
              style: archivo(
                92,
                weight: 850,
                width: LetterWidth.condensed,
                height: 1,
                color: palette.ink,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              kind.promise,
              style: archivo(19, weight: 480, color: palette.ink),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignInForm extends ConsumerStatefulWidget {
  const _SignInForm({required this.kind, required this.showsName});

  final AppKind kind;
  final bool showsName;

  @override
  ConsumerState<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends ConsumerState<_SignInForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    await ref
        .read(sessionProvider.notifier)
        .signIn(_email.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final (busy, problem) = switch (ref.watch(sessionProvider)) {
      SignedOut(:final busy, :final problem) => (busy, problem),
      _ => (true, null),
    };
    final today = ref.watch(todayProvider);

    return Theme(
      data: onTagTheme,
      child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showsName)
                Text(
                  'InspectTrail',
                  style: archivo(
                    46,
                    weight: 850,
                    width: LetterWidth.condensed,
                    height: 1,
                  ),
                ),
              Text(
                widget.kind.label,
                style: archivo(
                  widget.showsName ? 16 : 25,
                  weight: 720,
                  width: LetterWidth.wide,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _email,
                enabled: !busy,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                autocorrect: false,
                validator: (value) =>
                    value!.trim().isEmpty ? 'Enter your email.' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                enabled: !busy,
                obscureText: !_showPassword,
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    tooltip: _showPassword ? 'Hide password' : 'Show password',
                    icon: Icon(
                      _showPassword
                          ? Icons.visibility_off_sharp
                          : Icons.visibility_sharp,
                    ),
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                  ),
                ),
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                validator: (value) =>
                    value!.isEmpty ? 'Enter your password.' : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              if (problem != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      problem.message(widget.kind),
                      style: archivo(
                        14.5,
                        weight: 620,
                        color: Palette.tagStamp,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: busy ? null : _submit,
                child: Text(busy ? 'Signing in…' : 'Sign in'),
              ),
              const SizedBox(height: 26),
              PunchedMonths(month: today.month),
            ],
          ),
        ),
      ),
    );
  }
}
