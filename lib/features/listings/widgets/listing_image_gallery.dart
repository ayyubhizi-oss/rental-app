// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../translation/App Strings.dart';
// ─── Brand tokens ─────────────────────────────────────────────────────────────
const _kPrimary = kPrimary;
const _kTeal    = kTeal;
const _kGold    = kGold;

const LinearGradient _kGradient = LinearGradient(
  colors: [_kPrimary, _kTeal],
);

/// Inline image gallery — shown inside the SliverAppBar flexible space.
class ListingImageGallery extends StatelessWidget {
  final List images;
  final int currentImageIndex;
  final PageController pageController;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onImageTap;

  const ListingImageGallery({
    Key? key,
    required this.images,
    required this.currentImageIndex,
    required this.pageController,
    required this.onPageChanged,
    required this.onImageTap,
  }) : super(key: key);

  String _corsUrl(String url) =>
      kIsWeb ? 'https://corsproxy.io/?${Uri.encodeComponent(url)}' : url;

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) {
      return Container(
        height: 400,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _kPrimary.withOpacity(0.15),
              _kTeal.withOpacity(0.10),
            ],
          ),
        ),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.image_not_supported,
                size: 56, color: _kPrimary.withOpacity(0.3)),
            const SizedBox(height: 10),
            Text(AppStrings.s("no_photos"),
                style: TextStyle(
                    color: _kPrimary.withOpacity(0.5),
                    fontWeight: FontWeight.w600)),
          ]),
        ),
      );
    }

    return SizedBox(
      height: 400,
      child: Stack(
        children: [
          // ── Page view ─────────────────────────────────────────────────────
          PageView.builder(
            controller: pageController,
            onPageChanged: (i) {
              onPageChanged(i);
              HapticFeedback.selectionClick();
            },
            itemCount: images.length,
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () => onImageTap(index),
                child: Hero(
                  tag: 'gallery_image_$index',
                  child: Image.network(
                    _corsUrl(images[index] as String),
                    fit: BoxFit.cover,
                    width: double.infinity,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Container(
                        color: _kPrimary.withOpacity(0.05),
                        child: Center(
                          child: SizedBox(
                            width: 40, height: 40,
                            child: CircularProgressIndicator(
                              value: progress.expectedTotalBytes != null
                                  ? progress.cumulativeBytesLoaded /
                                  progress.expectedTotalBytes!
                                  : null,
                              strokeWidth: 3,
                              valueColor: const AlwaysStoppedAnimation(_kPrimary),
                            ),
                          ),
                        ),
                      );
                    },
                    errorBuilder: (_, __, ___) => Container(
                      color: _kPrimary.withOpacity(0.05),
                      child: Icon(Icons.image_not_supported,
                          size: 56, color: _kPrimary.withOpacity(0.3)),
                    ),
                  ),
                ),
              );
            },
          ),

          // ── Bottom gradient ───────────────────────────────────────────────
          Positioned(
            bottom: 0, left: 0, right: 0,
            child: Container(
              height: 140,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    kTransparent,
                    kBlack.withOpacity(0.20),
                    kBlack.withOpacity(0.60),
                  ],
                ),
              ),
            ),
          ),

          // ── Image counter pill (bottom-right) ─────────────────────────────
          Positioned(
            bottom: 20, right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: kBlack.withOpacity(0.55),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: kWhite.withOpacity(0.15), width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.image_rounded, size: 14, color: kWhite),
                  const SizedBox(width: 5),
                  Text(
                    '${currentImageIndex + 1}/${images.length}',
                    style: const TextStyle(
                      color: kWhite,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Dot indicators (bottom-center) ────────────────────────────────
          if (images.length > 1)
            Positioned(
              bottom: 22, left: 0, right: 0,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    images.length > 5 ? 5 : images.length,
                        (i) {
                      final activeIndex = currentImageIndex.clamp(
                          0, images.length > 5 ? 4 : images.length - 1);
                      final isActive = activeIndex == i;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width:  isActive ? 22 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          // Active dot uses brand gradient via a container trick
                          color: isActive ? _kPrimary : kWhite.withOpacity(0.45),
                          borderRadius: BorderRadius.circular(4),
                          boxShadow: isActive
                              ? [BoxShadow(
                            color: _kPrimary.withOpacity(0.5),
                            blurRadius: 6,
                          )]
                              : [],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Full-screen interactive image viewer.
class FullScreenImageGallery extends StatefulWidget {
  final List images;
  final int initialIndex;

  const FullScreenImageGallery({
    Key? key,
    required this.images,
    required this.initialIndex,
  }) : super(key: key);

  @override
  State<FullScreenImageGallery> createState() => _FullScreenImageGalleryState();
}

class _FullScreenImageGalleryState extends State<FullScreenImageGallery> {
  late PageController _pageController;
  late int _currentIndex;

  String _corsUrl(String url) =>
      kIsWeb ? 'https://corsproxy.io/?${Uri.encodeComponent(url)}' : url;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _pageController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBlack,
      body: Stack(
        children: [
          // ── Zoomable pager ─────────────────────────────────────────────
          PageView.builder(
            controller: _pageController,
            onPageChanged: (i) {
              setState(() => _currentIndex = i);
              HapticFeedback.selectionClick();
            },
            itemCount: widget.images.length,
            itemBuilder: (context, index) => InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Center(
                child: Hero(
                  tag: 'gallery_image_$index',
                  child: Image.network(
                    _corsUrl(widget.images[index] as String),
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          valueColor: const AlwaysStoppedAnimation(_kPrimary),
                        ),
                      );
                    },
                    errorBuilder: (_, __, ___) => const Icon(
                        Icons.image_not_supported,
                        color: kWhite38,
                        size: 60),
                  ),
                ),
              ),
            ),
          ),

          // ── Top bar ────────────────────────────────────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _CircleIconBtn(
                    icon: Icons.close_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  // Gradient counter pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: _kGradient,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: _kPrimary.withOpacity(0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Text(
                      '${_currentIndex + 1} / ${widget.images.length}',
                      style: const TextStyle(
                        color: kWhite,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Swipe hint ─────────────────────────────────────────────────
          if (widget.images.length > 1)
            Positioned(
              bottom: 32, left: 0, right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: kBlack.withOpacity(0.45),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.swipe_rounded,
                        size: 14, color: kWhite.withOpacity(0.7)),
                    const SizedBox(width: 6),
                    Text(AppStrings.s("swipe_to_browse_pinch_to_zoom"),
                      style: TextStyle(
                        color: kWhite.withOpacity(0.7),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CircleIconBtn extends StatelessWidget {
  final IconData     icon;
  final VoidCallback onTap;

  const _CircleIconBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: kBlack.withOpacity(0.5),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: kWhite, size: 22),
        ),
      ),
    );
  }
}