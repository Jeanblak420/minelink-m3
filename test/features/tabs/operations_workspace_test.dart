// OperationsWorkspace — the page shape behind the portal's Admin, Management
// and Workspace tabs and the driver's workspace. Rebuilt in the product's own
// parts on 2026-12-14 (driver review #19): it printed its title twice under a
// Title Case "Live Workspace" chip, in a w900 sans headline, over hand-rolled
// metric tiles, stock Material buttons and a bare sans section heading — and
// none of the six live portal tabs built on it had ever been photographed.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/tabs/widgets/operations_workspace.dart';

import '../../test_helpers/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  Future<void> pump(WidgetTester tester, {List<WorkspaceItem> items = const []})
      async {
    tester.view.physicalSize = const Size(412, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: OperationsWorkspace(
          title: 'Fleet workspace',
          subtitle: 'What the fleet is doing.',
          metrics: const [
            WorkspaceMetric(
                label: 'Trucks', value: '4', icon: Icons.local_shipping),
            WorkspaceMetric(
                label: 'Company',
                value: 'Roadhaul Logistics (Pty) Ltd',
                icon: Icons.business_outlined),
          ],
          actions: [
            WorkspaceAction(
                label: 'Fleet', icon: Icons.local_shipping, onPressed: () {}),
          ],
          sectionTitle: 'Fleet readiness',
          items: items,
          emptyTitle: 'Nothing yet',
          emptyMessage: 'It will appear here.',
          emptyIcon: Icons.inbox_outlined,
        ),
      ),
    ));
    await tester.pump();
  }

  testWidgets('it names the page once, in the editorial page header',
      (tester) async {
    await pump(tester);
    expect(find.text('Fleet workspace'), findsOneWidget,
        reason: 'the title is printed more than once');
    expect(
        find.ancestor(
            of: find.text('Fleet workspace'),
            matching: find.byType(MlPageHeader)),
        findsOneWidget);
    expect(find.text('Live Workspace'), findsNothing);
  });

  testWidgets('its parts are the product\'s own', (tester) async {
    await pump(tester, items: const [
      WorkspaceItem(
          title: 'JD 22 PL MP',
          subtitle: 'Assigned vehicle',
          icon: Icons.local_shipping,
          trailing: 'Assigned'),
    ]);
    expect(find.byType(MlStatCard), findsNWidgets(2));
    expect(
        find.ancestor(
            of: find.text('Fleet readiness'),
            matching: find.byType(MlSectionTitle)),
        findsOneWidget);
    expect(find.byType(MlButton), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(MlStatusBadge), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('a name in a metric is not cut on a phone', (tester) async {
    await pump(tester);
    final card = find.ancestor(
        of: find.text('Company'), matching: find.byType(MlStatCard));
    for (final p in tester.renderObjectList<RenderParagraph>(
        find.descendant(of: card, matching: find.byType(RichText)))) {
      expect(p.didExceedMaxLines, isFalse,
          reason: '"${p.text.toPlainText()}" is cut');
    }
  });

  testWidgets('an empty list says so in the product\'s empty state',
      (tester) async {
    await pump(tester);
    expect(find.byType(MlEmptyState), findsOneWidget);
  });
}
