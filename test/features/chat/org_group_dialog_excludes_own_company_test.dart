// The org-group dialog promises "Your own company is always included" and
// its doc says the caller's company "is not listed" — but
// `list_company_directory` is platform-wide by design (the onboarding
// employer picker needs every company), and nothing filtered the caller out.
// So your own company sat in the list as a tickable row, and ticking it
// spent one of the two places on yourself (shared review F28, 2026-12-14).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/auth/models/user_type.dart';
import 'package:flutter_application_1/features/chat/widgets/org_group_dialog.dart';
import 'package:flutter_application_1/features/company/services/company_service.dart';
import 'package:flutter_application_1/features/company/models/company_directory_entry.dart';

import '../../fixtures/screen_fixtures.dart';
import '../../test_helpers/test_supabase.dart';

void main() {
  setUpAll(ensureTestSupabaseInitialized);

  testWidgets('the caller\'s own company is not offered', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final own = fixtureCompany();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...companyScopeOverrides(),
        companyDirectoryProvider.overrideWith((ref) async => [
              CompanyDirectoryEntry(
                  id: own.id,
                  companyName: own.companyName,
                  orgType: OrgType.transporter),
              const CompanyDirectoryEntry(
                  id: 'co-mine',
                  companyName: 'Iron Hills Mining',
                  orgType: OrgType.mineSupplier),
            ]),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showOrgGroupDialog(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(CheckboxListTile, 'Iron Hills Mining'),
        findsOneWidget);
    expect(find.widgetWithText(CheckboxListTile, own.companyName),
        findsNothing);
  });
}
