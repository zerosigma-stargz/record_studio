import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../domain/models/take_record.dart';
import '../../../core/theme/ardi_colors.dart';
import '../../../core/theme/ardi_tokens.dart';
import '../../../core/theme/ardi_typography.dart';
import '../../../core/widgets/ardi_components.dart';
import '../../../core/widgets/ardi_window_title_bar.dart';
import '../view_models/takes_library_view_model.dart';

/// Screen 4: Takes & Recordings Library (`TakesLibrary.html`).
class TakesLibraryView extends StatefulWidget {
  const TakesLibraryView({
    super.key,
    required this.viewModel,
    required this.onBackToStudio,
    required this.onOpenTakeInPreview,
  });

  final TakesLibraryViewModel viewModel;
  final VoidCallback onBackToStudio;
  final ValueChanged<TakeRecord> onOpenTakeInPreview;

  @override
  State<TakesLibraryView> createState() => _TakesLibraryViewState();
}

class _TakesLibraryViewState extends State<TakesLibraryView> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _renameController = TextEditingController();
  String? _lastSelectedTakeId;
  bool _duplicatedFeedback = false;

  @override
  void dispose() {
    _searchController.dispose();
    _renameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final takes = vm.filteredTakes;
        final selected = vm.selectedTake;

        if (selected?.id != _lastSelectedTakeId) {
          _lastSelectedTakeId = selected?.id;
          _renameController.text = selected?.title ?? '';
        }

        return Scaffold(
          backgroundColor: ArdiColors.background,
          body: Column(
            children: [
              const ArdiWindowTitleBar(
                screenTitle: 'Takes & Recordings Library',
              ),
              _buildHeader(vm, takes.length),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ArdiSpacing.pageMargin,
                    vertical: ArdiSpacing.gutterXl,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1440),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final isWide = constraints.maxWidth >= 980;
                          final grid = _buildTakesGrid(
                            vm,
                            takes,
                            selected,
                            constraints.maxWidth >= 640 ? 2 : 1,
                          );
                          final inspector = _buildInspector(vm, selected);

                          if (isWide) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 8, child: grid),
                                const SizedBox(width: ArdiSpacing.gutterXl),
                                Expanded(flex: 4, child: inspector),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              grid,
                              const SizedBox(height: ArdiSpacing.gutterXl),
                              inspector,
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(TakesLibraryViewModel vm, int visibleCount) {
    return Container(
      decoration: const BoxDecoration(
        color: ArdiColors.surface,
        border: Border(
          bottom: BorderSide(color: ArdiColors.outlineVariant, width: 1),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: ArdiSpacing.pageMargin,
              vertical: ArdiSpacing.gutterSm,
            ),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ArdiColors.outlineVariant, width: 1),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      ArdiPillButton(
                        label: 'Back to Studio',
                        icon: Icons.arrow_back,
                        compact: true,
                        onPressed: widget.onBackToStudio,
                      ),
                      const SizedBox(width: ArdiSpacing.gutterMd),
                      Container(
                        height: 20,
                        width: 1,
                        color: ArdiColors.outlineVariant,
                      ),
                      const SizedBox(width: ArdiSpacing.gutterMd),
                      Flexible(
                        child: Text(
                          'Takes & Recordings Library',
                          style: ArdiTypography.headlineMd(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: ArdiSpacing.gutterSm),
                      Flexible(
                        child: Text(
                          'SESSION ARCHIVE · ${vm.allTakes.length} TAKES',
                          style: ArdiTypography.monoSm(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: ArdiSpacing.gutterSm),
                ArdiPillButton(
                  label: 'New Recording',
                  icon: Icons.fiber_manual_record,
                  variant: ArdiButtonVariant.primary,
                  onPressed: widget.onBackToStudio,
                ),
              ],
            ),
          ),

          // Filter Tabs & Search Bar
          Container(
            color: ArdiColors.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(
              horizontal: ArdiSpacing.pageMargin,
              vertical: ArdiSpacing.gutterSm,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: ArdiSpacing.gutterXs,
                    runSpacing: ArdiSpacing.gutterXs,
                    children: [
                      _LibraryFilterPill(
                        label: 'All Takes',
                        selected: vm.activeFilter == TakesFilter.all,
                        onTap: () => vm.setFilter(TakesFilter.all),
                      ),
                      _LibraryFilterPill(
                        label: 'Exported',
                        selected: vm.activeFilter == TakesFilter.exported,
                        onTap: () => vm.setFilter(TakesFilter.exported),
                      ),
                      _LibraryFilterPill(
                        label: 'Drafts',
                        selected: vm.activeFilter == TakesFilter.draft,
                        onTap: () => vm.setFilter(TakesFilter.draft),
                      ),
                      _LibraryFilterPill(
                        label: 'Starred (${vm.starredCount})',
                        selected: vm.activeFilter == TakesFilter.starred,
                        onTap: () => vm.setFilter(TakesFilter.starred),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: ArdiSpacing.gutterSm),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 220,
                      height: 34,
                      child: TextField(
                        controller: _searchController,
                        onChanged: vm.setSearchQuery,
                        style: ArdiTypography.bodySm(color: ArdiColors.onSurface),
                        decoration: InputDecoration(
                          hintText: 'Search takes...',
                          prefixIcon: const Icon(
                            Icons.search,
                            size: 16,
                            color: ArdiColors.onSurfaceVariant,
                          ),
                          filled: true,
                          fillColor: ArdiColors.surfaceContainerHigh,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: ArdiRadius.fullBorder,
                            borderSide: const BorderSide(
                              color: ArdiColors.outlineVariant,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: ArdiRadius.fullBorder,
                            borderSide: const BorderSide(
                              color: ArdiColors.outlineVariant,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: ArdiRadius.fullBorder,
                            borderSide: const BorderSide(
                              color: ArdiColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: ArdiSpacing.gutterSm),
                    Text(
                      '$visibleCount SHOWN',
                      style: ArdiTypography.monoSm(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTakesGrid(
    TakesLibraryViewModel vm,
    List<TakeRecord> takes,
    TakeRecord? selected,
    int crossAxisCount,
  ) {
    if (takes.isEmpty) {
      return ArdiCard(
        padding: const EdgeInsets.all(ArdiSpacing.section),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.video_library_outlined,
                size: 40,
                color: ArdiColors.primary,
              ),
              const SizedBox(height: ArdiSpacing.gutterMd),
              Text(
                vm.allTakes.isEmpty
                    ? 'Belum ada rekaman di Takes Library'
                    : 'Tidak ada take yang cocok dengan filter/pencarian',
                style: ArdiTypography.headlineMd(),
              ),
              const SizedBox(height: 6),
              Text(
                'Mulai rekaman layar + webcam pertama Anda di Recording Studio; hasil rekaman dan video render tersimpan otomatis di Documents/ArdiStudio.',
                style: ArdiTypography.bodySm(),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: ArdiSpacing.gutterLg),
              ArdiPillButton(
                label: 'Start First Recording',
                icon: Icons.fiber_manual_record,
                variant: ArdiButtonVariant.primary,
                onPressed: widget.onBackToStudio,
              ),
            ],
          ),
        ),
      );
    }

    final dateFmt = DateFormat('dd MMM · HH:mm');

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: ArdiSpacing.gutterLg,
        mainAxisSpacing: ArdiSpacing.gutterLg,
        childAspectRatio: 1.32,
      ),
      itemCount: takes.length,
      itemBuilder: (context, index) {
        final take = takes[index];
        final isSelected = take.id == selected?.id;
        final isExported = take.status == TakeStatus.exported;

        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => vm.selectTake(take.id),
            onDoubleTap: () => widget.onOpenTakeInPreview(take),
            child: AnimatedContainer(
              duration: ArdiMotion.stateChange,
              padding: const EdgeInsets.all(ArdiSpacing.gutterLg),
              decoration: BoxDecoration(
                color: isSelected
                    ? ArdiColors.surfaceContainerHigh
                    : ArdiColors.surfaceContainer,
                borderRadius: ArdiRadius.lgBorder,
                border: Border.all(
                  color: isSelected
                      ? ArdiColors.primary
                      : ArdiColors.outlineVariant,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: ArdiColors.surfaceContainerLowest,
                        borderRadius: ArdiRadius.mdBorder,
                        border: Border.all(color: ArdiColors.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _TakeThumbnail(take: take),
                          Positioned(
                            top: 6,
                            left: 6,
                            child: ArdiStatusBadge(
                              label: take.status.badgeLabel,
                              textColor: isExported
                                  ? ArdiColors.success
                                  : ArdiColors.warning,
                              backgroundColor: ArdiColors.surfaceContainerLowest
                                  .withValues(alpha: 0.90),
                            ),
                          ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: ArdiIconButton(
                              size: 30,
                              icon: take.starred ? Icons.star : Icons.star_border,
                              iconColor: take.starred
                                  ? ArdiColors.warning
                                  : ArdiColors.onSurfaceVariant,
                              borderColor: take.starred
                                  ? ArdiColors.warning.withValues(alpha: 0.6)
                                  : ArdiColors.outlineVariant,
                              tooltip: take.starred ? 'Unstar' : 'Star',
                              onPressed: () => vm.toggleStar(take.id),
                            ),
                          ),
                          Positioned(
                            bottom: 6,
                            left: 6,
                            child: ArdiStatusBadge(
                              label: take.formattedDuration,
                              backgroundColor: ArdiColors.surfaceContainerLowest
                                  .withValues(alpha: 0.90),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: ArdiSpacing.gutterMd),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${take.takeCode} · ${take.title}',
                              style: ArdiTypography.titleSm(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${dateFmt.format(take.createdAt)} · ${take.resolutionTag}',
                              style: ArdiTypography.bodySm(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: ArdiSpacing.gutterSm),
                      Text(
                        take.formattedFileSize,
                        style: ArdiTypography.monoSm(
                          color: isSelected
                              ? ArdiColors.primary
                              : ArdiColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInspector(TakesLibraryViewModel vm, TakeRecord? selected) {
    if (selected == null) {
      return ArdiCard(
        padding: const EdgeInsets.all(ArdiSpacing.gutterXl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Take Inspector', style: ArdiTypography.headlineMd()),
            const SizedBox(height: ArdiSpacing.gutterSm),
            Text(
              'Pilih salah satu take untuk melihat metadata, mengganti nama, membuka di Preview & Export, atau membuka foldernya di Windows Explorer.',
              style: ArdiTypography.bodySm(),
            ),
            const SizedBox(height: ArdiSpacing.gutterLg),
            ArdiPillButton(
              label: 'Open ArdiStudio Folder',
              icon: Icons.folder_open,
              expand: true,
              onPressed: vm.openSelectedInExplorer,
            ),
          ],
        ),
      );
    }

    final isExported = selected.status == TakeStatus.exported;

    return ArdiCard(
      padding: const EdgeInsets.all(ArdiSpacing.gutterXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: ArdiSpacing.gutterMd),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ArdiColors.outlineVariant),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Take Inspector', style: ArdiTypography.headlineMd()),
                      Text(
                        '${selected.title} · ${selected.formattedDuration}',
                        style: ArdiTypography.bodySm(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: ArdiSpacing.gutterSm),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ArdiPillButton(
                      label: selected.starred ? 'STARRED' : 'STAR',
                      icon: selected.starred ? Icons.star : Icons.star_border,
                      iconColor: selected.starred
                          ? ArdiColors.warning
                          : ArdiColors.onSurfaceVariant,
                      compact: true,
                      onPressed: () => vm.toggleStar(selected.id),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      selected.takeCode,
                      style: ArdiTypography.monoSm(color: ArdiColors.primary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: ArdiSpacing.gutterLg),

          Text('Take Name', style: ArdiTypography.labelSm()),
          const SizedBox(height: ArdiSpacing.gutterXs),
          TextField(
            controller: _renameController,
            style: ArdiTypography.bodyMd(),
            onSubmitted: vm.renameSelectedTake,
            onEditingComplete: () =>
                vm.renameSelectedTake(_renameController.text),
          ),
          const SizedBox(height: ArdiSpacing.gutterMd),

          // 2×2 Metadata Grid
          Row(
            children: [
              Expanded(
                child: _MetaBox(
                  label: 'Duration',
                  value: selected.formattedDuration,
                ),
              ),
              const SizedBox(width: ArdiSpacing.gutterSm),
              Expanded(
                child: _MetaBox(
                  label: 'Resolution',
                  value: selected.resolutionTag,
                ),
              ),
            ],
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          Row(
            children: [
              Expanded(
                child: _MetaBox(
                  label: 'File Size',
                  value: selected.formattedFileSize,
                  valueColor: ArdiColors.primary,
                ),
              ),
              const SizedBox(width: ArdiSpacing.gutterSm),
              Expanded(
                child: _MetaBox(
                  label: 'Status',
                  value: selected.status.badgeLabel,
                  valueColor:
                      isExported ? ArdiColors.success : ArdiColors.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: ArdiSpacing.gutterLg),
          const Divider(color: ArdiColors.outlineVariant, height: 1),
          const SizedBox(height: ArdiSpacing.gutterMd),

          ArdiPillButton(
            label: 'Open in Preview & Export',
            icon: Icons.play_circle,
            variant: ArdiButtonVariant.primary,
            expand: true,
            onPressed: () {
              vm.renameSelectedTake(_renameController.text);
              widget.onOpenTakeInPreview(selected);
            },
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          ArdiPillButton(
            label: _duplicatedFeedback ? 'Take Duplicated' : 'Duplicate Take',
            icon: Icons.content_copy,
            expand: true,
            onPressed: () async {
              await vm.duplicateSelectedTake();
              setState(() => _duplicatedFeedback = true);
              Future<void>.delayed(const Duration(milliseconds: 1400), () {
                if (mounted) setState(() => _duplicatedFeedback = false);
              });
            },
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          ArdiPillButton(
            label: 'Open in Explorer',
            icon: Icons.folder_open,
            expand: true,
            onPressed: vm.openSelectedInExplorer,
          ),
          const SizedBox(height: ArdiSpacing.gutterLg),
          const Divider(color: ArdiColors.outlineVariant, height: 1),
          const SizedBox(height: ArdiSpacing.gutterMd),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Remove from local archive',
                  style: ArdiTypography.bodySm(),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: ArdiSpacing.gutterSm),
              ArdiPillButton(
                label: vm.pendingDeleteConfirm ? 'Confirm Delete' : 'Delete Take',
                icon: Icons.delete_outline,
                variant: ArdiButtonVariant.dangerOutline,
                compact: true,
                onPressed: vm.requestOrConfirmDeleteSelectedTake,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TakeThumbnail extends StatelessWidget {
  const _TakeThumbnail({required this.take});

  final TakeRecord take;

  @override
  Widget build(BuildContext context) {
    final thumb = take.thumbnailPath;
    if (thumb != null && thumb.isNotEmpty && File(thumb).existsSync()) {
      return Image.file(File(thumb), fit: BoxFit.cover);
    }
    return Container(
      color: ArdiColors.surfaceContainerLowest,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.laptop_mac, size: 32, color: ArdiColors.tertiary),
          const SizedBox(height: 4),
          Text('CAMERA + LAPTOP COMPOSITE', style: ArdiTypography.monoSm()),
        ],
      ),
    );
  }
}

class _MetaBox extends StatelessWidget {
  const _MetaBox({
    required this.label,
    required this.value,
    this.valueColor = ArdiColors.onSurface,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ArdiSpacing.gutterMd,
        vertical: ArdiSpacing.gutterSm,
      ),
      decoration: BoxDecoration(
        color: ArdiColors.surfaceContainerLow,
        borderRadius: ArdiRadius.baseBorder,
        border: Border.all(color: ArdiColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: ArdiTypography.labelSm()),
          const SizedBox(height: 4),
          Text(value, style: ArdiTypography.monoSm(color: valueColor)),
        ],
      ),
    );
  }
}

class _LibraryFilterPill extends StatelessWidget {
  const _LibraryFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: ArdiMotion.stateChange,
          padding: const EdgeInsets.symmetric(
            horizontal: ArdiSpacing.gutterMd,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: selected
                ? ArdiColors.primaryContainer
                : ArdiColors.surfaceContainerHigh,
            borderRadius: ArdiRadius.fullBorder,
            border: Border.all(
              color: selected ? ArdiColors.primary : ArdiColors.outlineVariant,
            ),
          ),
          child: Text(
            label,
            style: ArdiTypography.labelSm(
              color: selected
                  ? ArdiColors.onPrimaryContainer
                  : ArdiColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
