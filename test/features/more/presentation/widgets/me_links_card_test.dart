import 'package:flutter/material.dart';
import 'package:flutter_pecha/core/analytics/analytics_providers.dart';
import 'package:flutter_pecha/core/analytics/analytics_service.dart';
import 'package:flutter_pecha/core/l10n/generated/app_localizations.dart';
import 'package:flutter_pecha/features/auth/presentation/providers/auth_notifier.dart';
import 'package:flutter_pecha/features/auth/presentation/providers/state_providers.dart';
import 'package:flutter_pecha/features/auth/presentation/state/auth_state.dart';
import 'package:flutter_pecha/features/connect/presentation/providers/connect_space_providers.dart';
import 'package:flutter_pecha/features/connect/presentation/screens/connect_tab_screen.dart';
import 'package:flutter_pecha/features/connect/presentation/widgets/connect_unread_dot.dart';
import 'package:flutter_pecha/features/group_chat/presentation/utils/chat_rooms_list.dart';
import 'package:flutter_pecha/features/group_profile/presentation/widgets/group_profile_skeleton.dart';
import 'package:flutter_pecha/features/more/presentation/widgets/me_card.dart';
import 'package:flutter_pecha/features/more/presentation/widgets/me_links_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedInAuth extends StateNotifier<AuthState> implements AuthNotifier {
  _SignedInAuth() : super(const AuthState(isLoggedIn: true));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingAnalytics implements AnalyticsService {
  final tapped = <Object?>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    for (final argument in [
      ...invocation.positionalArguments,
      ...invocation.namedArguments.values,
    ]) {
      if (argument is Map) tapped.add(argument['item']);
    }
    return Future<void>.value();
  }
}

void main() {
  Future<_RecordingAnalytics> pump(
    WidgetTester tester, {
    required bool showConnect,
    bool unread = false,
    VoidCallback? onListClosed,
  }) async {
    final analytics = _RecordingAnalytics();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => _SignedInAuth()),
          analyticsServiceProvider.overrideWithValue(analytics),
          // Still loading, so Connect opens on its skeleton.
          joinedSpacesProvider.overrideWithValue(
            const JoinedSpaces(spaces: [], isLoading: true),
          ),
          unreadSpacesProvider.overrideWithValue({
            if (unread) 'a': const SpaceUnread(chat: true),
          }),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MeLinksCard(
              stats: null,
              showConnect: showConnect,
              onListClosed: onListClosed,
            ),
          ),
        ),
      ),
    );
    return analytics;
  }

  List<String> labels(WidgetTester tester) => [
    for (final row in tester.widgetList<MeRow>(find.byType(MeRow))) row.label,
  ];

  testWidgets('Connect comes right after Bookmarks', (tester) async {
    await pump(tester, showConnect: true);

    expect(labels(tester).reversed.take(2), ['Connect', 'Bookmarks']);
    expect(find.byType(ConnectUnreadDot), findsNothing);
  });

  testWidgets('no Connect while the bottom bar has it', (tester) async {
    await pump(tester, showConnect: false);

    expect(labels(tester), isNot(contains('Connect')));
  });

  testWidgets('an unread space dots the row', (tester) async {
    await pump(tester, showConnect: true, unread: true);

    expect(
      find.descendant(
        of: find.widgetWithText(MeRow, 'Connect'),
        matching: find.byType(ConnectUnreadDot),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the row opens Connect, and Back returns to Me', (tester) async {
    var closed = 0;
    final analytics = await pump(
      tester,
      showConnect: true,
      onListClosed: () => closed++,
    );

    await tester.tap(find.text('Connect'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ConnectTabScreen), findsOneWidget);
    expect(find.byType(GroupProfileSkeleton), findsOneWidget);
    expect(analytics.tapped, ['connect']);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ConnectTabScreen), findsNothing);
    expect(find.text('Connect'), findsOneWidget);
    expect(closed, 1);
  });
}
