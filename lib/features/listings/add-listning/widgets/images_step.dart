// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io';

import '../../../../translation/App Strings.dart';
const _kPrimary      = kColorFF5B4FE9;
const _kPrimaryLight = kColorFFEEECFD;
const _kBorder       = kColorFFE4E6F0;
const _kSurface      = kColorFFF7F8FC;
const _kMuted        = kColorFF8A8FAB;

class ImagesStep extends StatelessWidget {
  final List<dynamic> images;
  // FIX: Accept stable unique keys from parent to avoid reorder glitches
  final List<int> imageKeys;
  final VoidCallback onAddTapped;
  final ValueChanged<int> onRemove;
  final void Function(int oldIndex, int newIndex) onReorder;

  const ImagesStep({
    Key? key,
    required this.images,
    required this.imageKeys,
    required this.onAddTapped,
    required this.onRemove,
    required this.onReorder,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Header ─────────────────────────────────────────────────────────
        Row(
          children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: _kPrimaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.image_rounded, size: 18, color: _kPrimary),
            ),
            const SizedBox(width: 12),
            Text(AppStrings.s("photos"),
              style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w700,
                color: kColorFF1A1D2E, letterSpacing: -0.3,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _kPrimaryLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${images.length} / 6',
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: _kPrimary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(AppStrings.s("first_photo_will_be_the_cover_hold_drag_to"),
          style: TextStyle(fontSize: 12, color: _kMuted),
        ),
        const SizedBox(height: 16),

        // ── Image list ──────────────────────────────────────────────────────
        if (images.isNotEmpty)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: images.length,
            onReorder: onReorder,
            itemBuilder: (_, index) => _ImageCard(
              // FIX: Use stable key from parent (not index) to prevent
              // widget identity confusion on reorder
              key: ValueKey(imageKeys[index]),
              image: images[index],
              index: index,
              onRemove: () => onRemove(index),
            ),
          ),

        const SizedBox(height: 12),

        // ── Add button ──────────────────────────────────────────────────────
        GestureDetector(
          onTap: images.length < 6 ? onAddTapped : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 100,
            decoration: BoxDecoration(
              color: images.length < 6 ? _kPrimaryLight : _kSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: images.length < 6 ? _kPrimary : _kBorder,
                width: 1.5,
              ),
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add_photo_alternate_rounded,
                    size: 28,
                    color: images.length < 6 ? _kPrimary : _kMuted,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    images.length < 6 ? 'Add Photos' : 'Maximum reached',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: images.length < 6 ? _kPrimary : _kMuted,
                    ),
                  ),
                  if (images.length < 6) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${6 - images.length} remaining',
                      style: const TextStyle(fontSize: 11, color: _kMuted),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ImageCard extends StatelessWidget {
  final dynamic image;
  final int index;
  final VoidCallback onRemove;

  const _ImageCard({
    Key? key,
    required this.image,
    required this.index,
    required this.onRemove,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      height: 180,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Image
          kIsWeb
              ? Image.memory(image, fit: BoxFit.cover)
              : Image.file(image as File, fit: BoxFit.cover),

          // Gradient overlay (bottom)
          Positioned(
            bottom: 0, left: 0, right: 0, height: 56,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    kBlack.withOpacity(0.55),
                    kTransparent,
                  ],
                ),
              ),
            ),
          ),

          // Cover badge + drag handle
          Positioned(
            top: 10, left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: index == 0 ? _kPrimary : kBlack54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.drag_indicator_rounded,
                      color: kWhite, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    index == 0 ? 'Cover' : 'Photo ${index + 1}',
                    style: const TextStyle(
                        color: kWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),

          // Remove button
          Positioned(
            top: 8, right: 8,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                width: 30, height: 30,
                decoration: const BoxDecoration(
                  color: kColorFFE53935,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close_rounded,
                    color: kWhite, size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}