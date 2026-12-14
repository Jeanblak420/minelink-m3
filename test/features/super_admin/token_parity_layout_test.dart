import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:flutter_application_1/core/layout/app_breakpoints.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/profile/widgets/company_token_requests_panel.dart';
import 'package:flutter_application_1/features/super_admin/data/models/models.dart';
import 'package:flutter_application_1/features/super_admin/providers/super_admin_providers.dart';
import 'package:flutter_application_1/features/super_admin/screens/token_history_screen.dart';
import 'package:flutter_application_1/features/super_admin/screens/token_requests_screen.dart';

import '../../fixtures/console_capture_fixtures.dart';
import '../../test_helpers/test_supabase.dart';

void main() {
  setUpAll(() async {
    await ensureTestSupabaseInitialized();
  });

  group('token parity layout', () {
    testWidgets('TokenRequestsScreen has no inner AppBar under shell', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            openTokenRequestsProvider.overrideWith(
              (ref) async => <TokenRequest>[],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const TokenRequestsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppBar), findsNothing);
      expect(find.text('Queue is clear'), findsOneWidget);
    });

    testWidgets('TokenRequestsScreen opens with the page header, and its count',
        (tester) async {
      // This screen went straight to the list — no title, no description,
      // no count — which no other console screen does (token history had the
      // same fault). Found 2026-08-23 in the Phase 3 pass.
      final three = kTokenRequests;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            openTokenRequestsProvider.overrideWith((ref) async => three),
            tokenRequestsRealtimeProvider.overrideWithValue(null),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: TokenRequestsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final header = find.byType(MlPageHeader);
      expect(header, findsOneWidget);
      expect(tester.widget<MlPageHeader>(header).title, 'Token requests');
      expect(tester.widget<MlPageHeader>(header).meta,
          '${three.length} open requests');
    });

    testWidgets('TokenHistoryScreen uses in-body TabBar without AppBar', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tokenHistoryAuditLogsProvider.overrideWith(
              (ref, orgType) async => <AuditLog>[],
            ),
          ],
          child: MaterialApp(
          theme: AppTheme.darkTheme,
            home: TokenHistoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(TabBar), findsOneWidget);
      expect(find.text('Transporters'), findsOneWidget);
    });

    testWidgets('CompanyTokenRequestsPanel stacks actions on narrow width', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: SingleChildScrollView(
                child: CompanyTokenRequestsPanel(companyId: 'test-co'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Request more seats'), findsOneWidget);
      expect(find.text('Renew token'), findsOneWidget);
      expect(find.text('Request new token'), findsOneWidget);

      // Measured, not counted: the three actions stack, each the full width
      // of the panel's content. (This used to count SizedBox(width:
      // infinity) wrappers, which pinned how it was built rather than what a
      // reader sees; the panel moved to MlButton(expand:) on 2026-12-14.)
      final rects = [
        for (final t in const ['Request more seats', 'Renew token', 'Request new token'])
          tester.getRect(find.ancestor(of: find.text(t), matching: find.byType(MlButton)).first),
      ];
      expect(rects[1].top, greaterThan(rects[0].bottom - 0.5));
      expect(rects[2].top, greaterThan(rects[1].bottom - 0.5));
      for (final r in rects) {
        expect(r.width, closeTo(rects.first.width, 0.5));
        expect(r.width, greaterThan(360 * 0.75));
      }
    });

    testWidgets('CompanyTokenRequestsPanel uses wrap on wide width', (tester) async {
      const wideWidth = AppBreakpoints.dashboardWideMin + 100;
      await tester.binding.setSurfaceSize(const Size(wideWidth, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: SizedBox(
                width: wideWidth,
                child: CompanyTokenRequestsPanel(companyId: 'test-co'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Wrap), findsOneWidget);
    });
  });
}
