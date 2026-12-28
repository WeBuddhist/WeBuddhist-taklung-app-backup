import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pecha/core/brand/brand.dart';
import 'package:flutter_pecha/core/extensions/context_ext.dart';
import 'package:flutter_pecha/features/connect/presentation/utils/connect_post_link_utils.dart';
import 'package:flutter_pecha/features/group_profile/presentation/widgets/group_event_live_player.dart';
import 'package:flutter_pecha/features/group_profile/presentation/widgets/group_event_live_toggles.dart';
import 'package:flutter_pecha/features/live/presentation/providers/live_providers.dart';
import 'package:flutter_pecha/features/live/presentation/widgets/live_chapters_tab.dart';
import 'package:flutter_pecha/features/live/presentation/widgets/live_message.dart';
import 'package:flutter_pecha/features/plans/presentation/widgets/plan_navigation/plan_embedded_host.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A stream to try the Live tab with while no event is live: debug builds
/// only, never a release.
///
/// ```sh
/// --dart-define=LIVE_TEST_YOUTUBE=https://www.youtube.com/watch?v=<id>
/// --dart-define=LIVE_TEST_TEXT_ID=<library text id>   # optional, Chapters
/// ```
///
/// With it, the tab shows even without `BRAND_LIVE_EVENT_ID` and plays that
/// video as live. With no event there is no reciter to follow, so Live text
/// waits. Chapters lists [textId], or the last text a session was on.
abstract final class LiveTestStream {
  static const String _youtube = String.fromEnvironment('LIVE_TEST_YOUTUBE');
  static const String _textId = String.fromEnvironment('LIVE_TEST_TEXT_ID');

  /// The test video's YouTube id; null in a release, or when not set.
  static String? get videoId {
    final value = _youtube.trim();
    if (!kDebugMode || value.isEmpty) return null;
    return ConnectPostLinkUtils.youtubeVideoId(value) ?? value;
  }

  static String? get textId {
    final value = _textId.trim();
    return !kDebugMode || value.isEmpty ? null : value;
  }
}

/// Whether the bottom bar carries the Live tab: the brand has Live on and
/// names its event, or, in a debug build, a test stream stands in for it.
bool get showsLiveTab =>
    Brand.showsLive || (Brand.featureLive && LiveTestStream.videoId != null);

/// The Live tab playing [LiveTestStream.videoId] instead of an event.
class LiveTestBody extends ConsumerStatefulWidget {
  const LiveTestBody({super.key, required this.videoId});

  final String videoId;

  @override
  ConsumerState<LiveTestBody> createState() => _LiveTestBodyState();
}

class _LiveTestBodyState extends ConsumerState<LiveTestBody>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _chapters = PlanEmbeddedController();
  bool _audioOnly = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this)..addListener(_onChanged);
    _chapters.addListener(_onChanged);
  }

  @override
  void dispose() {
    _tabs
      ..removeListener(_onChanged)
      ..dispose();
    _chapters
      ..removeListener(_onChanged)
      ..dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final textId = LiveTestStream.textId ?? ref.watch(liveLastTextIdProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 40,
          child: GroupEventLiveBar(
            height: 40,
            start: const [],
            toggle: GroupEventMediaToggle(
              audioOnly: _audioOnly || _chapters.isPanelOpen,
              onChanged: (audioOnly) => setState(() => _audioOnly = audioOnly),
            ),
          ),
        ),
        GroupEventLivePlayer(
          videoId: widget.videoId,
          eventId: '',
          groupId: '',
          isLive: true,
          // Keeps the live analytics off: there is no event to log against.
          isReplay: true,
          subtitle: 'Test stream',
          audioOnly: _audioOnly || _chapters.isPanelOpen,
        ),
        Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: TabBar(
            controller: _tabs,
            tabs: [
              Tab(text: context.l10n.live_tab_text),
              Tab(text: context.l10n.live_tab_chapters),
            ],
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _tabs.index,
            children: [
              LiveMessage(text: context.l10n.live_waiting_for_session),
              LiveChaptersTab(textId: textId, controller: _chapters),
            ],
          ),
        ),
      ],
    );
  }
}
