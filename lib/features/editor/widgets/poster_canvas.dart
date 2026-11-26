import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/models/brand_profile.dart';
import '../../../core/models/collage_report.dart';
import '../../../core/models/collage_template.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/models/slot_data.dart';
import '../../../core/utils/date_formatter_id.dart';
import '../../../core/widgets/brand_logo.dart';

/// Renders the full report poster: header (logo + institution + title +
/// date), photo grid (from the template slots) and footer badge (URL).
///
/// All layout is computed from the template's relative coordinates so the
/// same template works on any [CanvasRatio].
final class PosterCanvas extends StatelessWidget {
  const PosterCanvas({
    super.key,
    required this.report,
    required this.template,
    this.profile,
  });

  final CollageReport report;
  final CollageTemplate template;
  final BrandProfile? profile;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: report.canvasRatio.value,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final gap = template.gap * w;
          final margin = template.margin * w;
          // A little extra breathing room around the poster content.
          final extraPadding = w * 0.03;

          return DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.base, AppColors.posterBgEnd],
                stops: [0.3, 1.0],
              ),
            ),
            child: Container(
              padding: EdgeInsets.all(margin + extraPadding),
              child: Column(
              children: [
                // --- Header ---
                _PosterHeader(
                  report: report,
                  profile: profile,
                  logoSize: h * 0.078,
                ),
                SizedBox(height: gap * 1.5),

                // --- Photo grid (mandatory 4:3 landscape container;
                //     slots are laid out inside it by the template) ---
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: CollageTemplate.gridAspectRatio,
                      child: LayoutBuilder(
                        builder: (context, gridConstraints) {
                          final gw = gridConstraints.maxWidth;
                          final gh = gridConstraints.maxHeight;
                          return Stack(
                            children: [
                              for (var i = 0; i < template.slots.length; i++)
                                _positionedSlot(
                                  context,
                                  template.slots[i],
                                  index: i,
                                  gridWidth: gw,
                                  gridHeight: gh,
                                  gap: gap,
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),

                SizedBox(height: gap * 2),

                // --- Footer badge ---
                _PosterFooter(height: h * 0.055),
              ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _positionedSlot(
    BuildContext context,
    TemplateSlot slot, {
    required int index,
    required double gridWidth,
    required double gridHeight,
    required double gap,
  }) {
    final r = slot.rect;
    return Positioned(
      left: r.left * gridWidth + gap / 2,
      top: r.top * gridHeight + gap / 2,
      width: r.width * gridWidth - gap,
      height: r.height * gridHeight - gap,
      child: _PosterSlot(data: report.slots[index]),
    );
  }
}

/// Header zone: logo + institution lines, then centered title block.
class _PosterHeader extends StatelessWidget {
  const _PosterHeader({
    required this.report,
    required this.profile,
    required this.logoSize,
  });

  final CollageReport report;
  final BrandProfile? profile;
  final double logoSize;

  @override
  Widget build(BuildContext context) {
    final unit = (profile?.namaUnit ?? '').toUpperCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Image.asset(
              'assets/branding/pengayoman_logo_w_text.png',
              height: logoSize * 0.8,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const BrandLogo(size: 44),
            ),
            const SizedBox(width: 10),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          report.judul.toUpperCase(),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: logoSize * 0.52,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
            letterSpacing: 0.6,
          ),
        ),
        if (unit.isNotEmpty)
          Text(
            unit,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: logoSize * 0.42,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
              letterSpacing: 0.5,
              height: 1.2,
            ),
          ),
        const SizedBox(height: 4),
        Text(
          DateFormatterId.full(report.tanggalLaporan),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: logoSize * 0.4,
            fontWeight: FontWeight.w400,
            color: AppColors.onSurface,
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Single photo slot in the exported poster. Renders the picked photo
/// with the same cover-fit and pan/zoom transform configured in the editor.
/// Empty slots fall back to a subtle placeholder.
class _PosterSlot extends StatelessWidget {
  const _PosterSlot({required this.data});

  final SlotData data;

  @override
  Widget build(BuildContext context) {
    final filled = !data.isEmpty && File(data.fotoPath!).existsSync();
    return Container(
      decoration: BoxDecoration(
        color: AppColors.slotPlaceholder,
        borderRadius: BorderRadius.circular(4),
      ),
      child: filled ? _buildPhoto() : _buildPlaceholder(),
    );
  }

  Widget _buildPhoto() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          // Mirrors the editor slot exactly: cover-fit image sized to the
          // slot, transformed by the persisted pan/zoom matrix and clipped
          // to the slot bounds — so what the user framed is what exports.
          return ClipRect(
            child: Transform(
              transform: Matrix4.identity()
                ..translateByDouble(data.offset.dx, data.offset.dy, 0, 1)
                ..scaleByDouble(data.scale, data.scale, 1, 1),
              child: SizedBox(
                width: w,
                height: h,
                child: Image.file(
                  File(data.fotoPath!),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => _buildPlaceholder(),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPlaceholder() {
    return const Center(
      child: Icon(
        Icons.photo_camera_rounded,
        size: 28,
        color: AppColors.outline,
      ),
    );
  }
}

/// Footer zone: "sumut.kemenkum.go.id" pill asset (navy pill + golden
/// globe) from branding assets, aligned right like the drawn original.
class _PosterFooter extends StatelessWidget {
  const _PosterFooter({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Image.asset(
        'assets/branding/web_kanwil_sumut.png',
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );
  }
}
