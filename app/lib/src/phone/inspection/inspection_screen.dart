import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/motion.dart';
import '../../design/palette.dart';
import '../../today.dart';
import '../correction.dart';
import '../evidence/photo_screen.dart';
import '../phone_page.dart';
import '../store/inspection_store.dart';
import '../store/phone_database.dart';
import '../sync.dart';
import '../work.dart';
import 'old_draft_page.dart';
import 'punch_strip.dart';
import 'question_page.dart';
import 'review_page.dart';
import 'rules.dart';

class InspectionScreen extends ConsumerStatefulWidget {
  const InspectionScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<InspectionScreen> createState() => _InspectionScreenState();
}

class _InspectionScreenState extends ConsumerState<InspectionScreen> {
  PageController? _pages;
  int _page = 0;
  bool _turning = false;
  Timer? _arrival;
  bool _finishing = false;
  bool _justFinished = false;

  /// Decided when the screen opens, so that a change of the supervisor does not
  /// interrupt who is answering.
  bool? _startedForAnother;

  InspectionStore get _store => ref.read(inspectionStoreProvider);

  @override
  void dispose() {
    _arrival?.cancel();
    _pages?.dispose();
    super.dispose();
  }

  /// Opens where the person stopped.
  PageController _controllerFor(WorkItem work) {
    if (_pages case final pages?) return pages;
    final next = work.assessment.outcomes.indexOf(Outcome.unanswered);
    _page = next < 0 ? work.items.length : next;
    return _pages = PageController(initialPage: _page);
  }

  /// A tap while the page turns is a hurried repetition of the last one.
  Future<void> _show(int page) async {
    if (_turning) return;
    FocusScope.of(context).unfocus();
    if (reducesMotion(context)) return _pages!.jumpToPage(page);
    _turning = true;
    await _pages!.animateToPage(
      page,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
    _turning = false;
  }

  void _advance(int page) {
    _arrival = Timer(const Duration(milliseconds: 1200), () {});
    unawaited(_show(page));
  }

  /// Whoever is used to tapping the button also taps it after the page turned
  /// by itself, and would skip a question without seeing it.
  void _next(WorkItem work) {
    final unseen =
        (_arrival?.isActive ?? false) &&
        work.assessment.outcomes[_page] == Outcome.unanswered;
    if (!unseen) _show(_page + 1);
  }

  void _notify(String text) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save(Answer answer) async {
    try {
      _noticeSignature(dropped: await _store.saveAnswer(answer));
    } on Object {
      if (mounted) {
        _notify('The last answer was not saved. Check the phone storage.');
      }
    }
  }

  void _noticeSignature({required bool dropped}) {
    if (dropped && mounted) _notify(signatureDroppedText);
  }

  Future<void> _removePhoto(EvidenceFile photo) async {
    try {
      _noticeSignature(dropped: await _store.removePhoto(widget.id, photo.id));
    } on Object {
      if (mounted) {
        _notify('The photo was not removed. Check the phone storage.');
      }
    }
  }

  Future<void> _finish() async {
    setState(() => _finishing = true);
    try {
      await _store.finish(widget.id, ref.read(clockProvider)());
      _justFinished = true;
      unawaited(ref.read(syncProvider.notifier).send());
      await Future<void>.delayed(const Duration(milliseconds: 330));
      unawaited(HapticFeedback.heavyImpact());
    } on StateError {
      if (mounted) _notify('Something is still missing in this inspection.');
    } on PlatformException {
      if (mounted) {
        _notify('The phone could not seal the inspection. Try again.');
      }
    } on Exception {
      if (mounted) {
        _notify(
          'The inspection was not finished. Free some space on the phone '
          'and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  Future<void> _sendAgain() async {
    try {
      await ref.read(syncProvider.notifier).tryAgain(widget.id);
    } on Exception {
      if (mounted) _notify('It was not sent. Check the phone storage.');
    }
  }

  Future<bool> _confirmDiscard(WorkItem work) async =>
      await showHangingDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('Discard this inspection?'),
          content: Text(
            'The answers of ${work.equipment.code} are deleted from this phone '
            'and cannot be recovered.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Discard answers'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep inspecting'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _continueForAssignment() async {
    try {
      await _store.continueForAssignment(widget.id);
      if (mounted) setState(() => _startedForAnother = false);
    } on Exception {
      if (mounted) _notify('Nothing changed. Check the phone storage.');
    }
  }

  Future<void> _startAgain(WorkItem work) async {
    if (!await _confirmDiscard(work) || !mounted) return;
    final router = GoRouter.of(context);
    try {
      final id = await _store.startAgain(widget.id, ref.read(clockProvider)());
      unawaited(router.pushReplacement('/inspection/$id'));
    } on Object {
      if (mounted) {
        _notify('The inspection did not start again. Check the phone storage.');
      }
    }
  }

  Future<void> _discard(WorkItem work) async {
    if (!await _confirmDiscard(work) || !mounted) return;
    final router = GoRouter.of(context);
    try {
      await _store.discard(widget.id);
      router.go('/');
    } on Exception {
      if (mounted) {
        _notify('The answers were not deleted. Check the phone storage.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(inspectionProvider(widget.id));
    final work = state.value;
    if (work == null) {
      return PhonePage(
        title: 'Inspection',
        body: Center(
          child: state.isLoading
              ? const CircularProgressIndicator(semanticsLabel: 'Loading')
              : const Padding(
                  padding: EdgeInsets.all(28),
                  child: Text('This inspection is no longer on this phone.'),
                ),
        ),
      );
    }
    if (work.inspection!.finishedAt != null) {
      return PhonePage(
        title: 'Finished inspection',
        bottom: work.inspection!.delivery == Delivery.refused
            ? ShelfButton(
                label: 'Send again',
                icon: Icons.refresh_sharp,
                onPressed: _sendAgain,
              )
            : ShelfButton(
                label: 'Back to my inspections',
                onPressed: () => context.go('/'),
              ),
        body: ReviewPage(
          work: work,
          today: ref.watch(todayProvider),
          slams: _justFinished,
        ),
      );
    }

    if (_startedForAnother ??= work.startedForAnother) {
      return OldDraftPage(
        work: work,
        today: ref.watch(todayProvider),
        onStartAgain: () => _startAgain(work),
        onContinue: _continueForAssignment,
      );
    }

    final pages = _controllerFor(work);
    final total = work.items.length;
    final assessment = work.assessment;
    final reviewing = _page == total;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final lyingDown = MediaQuery.sizeOf(context).height < 480;
    final reason = reviewing ? null : work.returnReason;
    return PhonePage(
      title: work.equipment.code,
      leading: IconButton(
        tooltip: 'Leave and continue later',
        icon: const Icon(Icons.close_sharp),
        onPressed: () => context.canPop() ? context.pop() : context.go('/'),
      ),
      actions: [
        if (reason != null && lyingDown)
          IconButton(
            tooltip: 'What to correct',
            icon: const Icon(Icons.published_with_changes_sharp),
            onPressed: () => showReturnReason(context, reason),
          ),
        IconButton(
          tooltip: 'Discard inspection',
          icon: const Icon(Icons.delete_outline_sharp),
          onPressed: () => _discard(work),
        ),
      ],
      bottom: Row(
        spacing: 10,
        children: [
          if (_page > 0)
            IconButton(
              tooltip: 'Previous question',
              iconSize: 28,
              color: Palette.of(context).onStructure,
              icon: const Icon(Icons.arrow_back_sharp),
              onPressed: () => _show(_page - 1),
            ),
          Expanded(
            child: reviewing
                ? _lastStep(work)
                : ShelfButton(
                    label: _page == total - 1
                        ? 'Review answers'
                        : 'Next question',
                    onPressed: () => _next(work),
                  ),
          ),
        ],
      ),
      body: Column(
        verticalDirection: VerticalDirection.up,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: PageView.builder(
              controller: pages,
              onPageChanged: (page) => setState(() => _page = page),
              itemCount: total + 1,
              itemBuilder: (_, index) => index == total
                  ? ReviewPage(
                      work: work,
                      today: ref.watch(todayProvider),
                      onSelect: _show,
                      onSign: _sign,
                    )
                  : _question(work, index),
            ),
          ),
          Revealing(
            child: reason == null || typing || lyingDown
                ? null
                : CorrectionBanner(reason),
          ),
          PunchStrip(
            outcomes: assessment.outcomes,
            current: _page,
            onSelect: _show,
          ),
        ],
      ),
    );
  }

  void _sign() => context.push('/inspection/${widget.id}/signature');

  Widget _lastStep(WorkItem work) =>
      work.assessment.isComplete && !work.isSigned
      ? ShelfButton(
          label: 'Collect signature',
          icon: Icons.draw_sharp,
          onPressed: _sign,
        )
      : ShelfButton(
          label: 'Finish and seal',
          icon: Icons.lock_sharp,
          onPressed: _finishing || !work.assessment.isComplete ? null : _finish,
        );

  Widget _question(WorkItem work, int index) {
    final item = work.items[index];
    return QuestionPage(
      key: ValueKey(item.id),
      number: index + 1,
      total: work.items.length,
      item: item,
      answer:
          work.answers[item.id] ??
          Answer(
            inspectionId: widget.id,
            itemId: item.id,
            value: '',
            note: '',
            notApplicable: false,
          ),
      photos: work.photosOf(item.id),
      photoProblem: work.photosOf(item.id).length >= maximumPhotosOfItem
          ? '$maximumPhotosOfItem photos is the limit for one question.'
          : work.photoCount >= maximumPhotos
          ? '$maximumPhotos photos is the limit for one inspection.'
          : null,
      onTakePhoto: () {
        FocusScope.of(context).unfocus();
        context.push('/inspection/${widget.id}/photo/${item.id}');
      },
      onRemovePhoto: _removePhoto,
      onChanged: _save,
      onAdvance: () {
        if (mounted && _page == index) _advance(index + 1);
      },
    );
  }
}
