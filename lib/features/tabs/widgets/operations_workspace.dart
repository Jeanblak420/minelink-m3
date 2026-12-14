import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:flutter_application_1/core/design/tokens/m3/ml_typography.dart';

import 'package:flutter/material.dart';

class WorkspaceMetric {
  final String label;
  final String value;
  final IconData icon;

  const WorkspaceMetric({
    required this.label,
    required this.value,
    required this.icon,
  });
}

class WorkspaceAction {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool isPrimary;

  const WorkspaceAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.isPrimary = false,
  });
}

class WorkspaceItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final String? trailing;
  final VoidCallback? onTap;

  const WorkspaceItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.trailing,
    this.onTap,
  });
}

class OperationsWorkspace extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<WorkspaceMetric> metrics;
  final List<WorkspaceAction> actions;
  final String sectionTitle;
  final List<WorkspaceItem> items;
  final Widget? sectionTrailing;
  final String emptyTitle;
  final String emptyMessage;
  final IconData emptyIcon;
  final Widget? footer;

  const OperationsWorkspace({
    super.key,
    required this.title,
    required this.subtitle,
    required this.metrics,
    required this.actions,
    required this.sectionTitle,
    required this.items,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.emptyIcon,
    this.sectionTrailing,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final semantic = MlSemantic.of(context);
    // Rebuilt in the product's own parts (driver review #19, 2026-12-14). It
    // was the last page shape outside the design system: a gradient hero
    // printing the title TWICE (a chip and a w900 sans headline) under a
    // Title Case "Live Workspace" chip, 190px hand-rolled metric tiles, stock
    // Material buttons, a bare sans section heading and ListTiles in tinted
    // boxes. Eight tab screens share it and six are live portal tabs (Admin,
    // Management, Workspace) that no render had ever photographed.
    return MlPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MlPageHeader(title: title, description: subtitle),
          if (metrics.isNotEmpty)
            MlTileGrid(
              minTileWidth: 220,
              gap: 12,
              children: [
                for (final metric in metrics)
                  MlStatCard(
                    icon: metric.icon,
                    value: metric.value,
                    label: metric.label,
                    // A metric here can be a name ("Company"), not a figure.
                    valueMaxLines: 2,
                  ),
              ],
            ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final action in actions)
                  action.isPrimary
                      ? MlButton.tonal(
                          label: action.label,
                          icon: action.icon,
                          onPressed: action.onPressed,
                        )
                      : MlButton.outline(
                          label: action.label,
                          icon: action.icon,
                          onPressed: action.onPressed,
                        ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          MlSectionTitle(
            sectionTitle,
            action: sectionTrailing,
            margin: const EdgeInsets.only(bottom: 12),
          ),
          if (items.isEmpty)
            MlCard(
              child: MlEmptyState(
                icon: emptyIcon,
                title: emptyTitle,
                message: emptyMessage,
              ),
            )
          else
            for (final item in items) ...[
              MlCard(
                onTap: item.onTap,
                child: Row(
                  children: [
                    MlIconWell(icon: item.icon, tone: MlTone.accent, size: 44),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: context.mlText.titleSmall.copyWith(
                              color: semantic.textStrong,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.subtitle,
                            style: context.mlText.bodySmall.copyWith(
                              color: semantic.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (item.trailing != null) ...[
                      const SizedBox(width: 10),
                      MlStatusBadge.forStatus(item.trailing!),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          if (footer != null) ...[const SizedBox(height: 20), footer!],
        ],
      ),
    );
  }
}
