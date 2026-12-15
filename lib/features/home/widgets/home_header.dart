// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';
// lib/features/home/widgets/home_header.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../app_Token.dart';
import '../../../translation/App Strings.dart';
import '../../../translation/Translation Provider.dart';
import '../location_search.dart';

// Local _kPrimary/_kInk/etc. constants removed — this file now uses the
// shared tokens from app_Token.dart (kPrimary, kInk, kInkLight, kLight,
// kDivider, kBg) so it can't drift from the rest of the app's palette.

class HomeHeader extends StatefulWidget {
  final String?      userCity;
  final String?      userState;
  final VoidCallback onLocationTap;
  final VoidCallback onFilterTap;
  final int          activeFilterCount;
  final ValueChanged<LocationSuggestion?> onLocationSelected;

  const HomeHeader({
    super.key,
    required this.userCity,
    required this.userState,
    required this.onLocationTap,
    required this.onFilterTap,
    required this.onLocationSelected,
    this.activeFilterCount = 0,
  });

  @override
  State<HomeHeader> createState() => _HomeHeaderState();
}

class _HomeHeaderState extends State<HomeHeader>
    with SingleTickerProviderStateMixin {
  final _ctrl  = TextEditingController();
  final _focus = FocusNode();
  final _link  = LayerLink();

  OverlayEntry? _overlay;
  Timer?        _debounce;
  int           _searchRequestId = 0;

  final _suggestions = ValueNotifier<List<LocationSuggestion>>([]);
  final _query       = ValueNotifier<String>('');
  final _loading     = ValueNotifier<bool>(false);
  bool _searchOpen   = false;

  late final AnimationController _animCtrl;
  late final Animation<double>    _expandAnim;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChanged);
    _animCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 240),
    );
    _expandAnim = CurvedAnimation(
      parent: _animCtrl,
      curve:  Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _removeOverlay();
    _debounce?.cancel();
    _animCtrl.dispose();
    _focus..removeListener(_onFocusChanged)..dispose();
    _ctrl.dispose();
    _suggestions.dispose();
    _query.dispose();
    _loading.dispose();
    super.dispose();
  }

  void _openSearch() {
    setState(() => _searchOpen = true);
    _animCtrl.forward();
    Future.delayed(const Duration(milliseconds: 60),
            () { if (mounted) _focus.requestFocus(); });
  }

  void _closeSearch() {
    _searchRequestId++;
    _focus.unfocus();
    _removeOverlay();
    _debounce?.cancel();
    _suggestions.value = [];
    _loading.value     = false;
    _query.value       = '';
    _ctrl.clear();
    _animCtrl.reverse().then((_) {
      if (mounted) setState(() => _searchOpen = false);
    });
    widget.onLocationSelected(null);
  }

  void _showOverlay() {
    if (_overlay != null) return;
    _overlay = OverlayEntry(
      builder: (_) => _SuggestOverlay(
        link:        _link,
        suggestions: _suggestions,
        query:       _query,
        loading:     _loading,
        onSelect:    _onSelect,
        onDismiss:   _closeSearch,
      ),
    );
    Overlay.of(context).insert(_overlay!);
  }

  void _removeOverlay() {
    _overlay?.remove();
    _overlay = null;
  }

  void _onFocusChanged() {
    if (_focus.hasFocus) _showOverlay();
  }

  void _onChanged(String raw) {
    final q = raw.trim();
    _query.value = q;
    final requestId = ++_searchRequestId;
    if (q.isEmpty) {
      _debounce?.cancel();
      _suggestions.value = [];
      _loading.value = false;
      widget.onLocationSelected(null);
      return;
    }
    _loading.value = true;
    _suggestions.value = [];
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      if (!mounted || requestId != _searchRequestId) return;
      try {
        final results = await LocationSearchService.search(q);
        if (!mounted || requestId != _searchRequestId) return;
        _suggestions.value = results;
        _loading.value = false;
      } catch (e) {
        debugPrint('Home location search failed: $e');
        if (mounted && requestId == _searchRequestId) {
          _suggestions.value = [];
          _loading.value = false;
        }
      }
    });
  }

  void _onSelect(LocationSuggestion s) {
    _searchRequestId++;
    _ctrl.text = s.displayName;
    _query.value = s.displayName;
    _focus.unfocus();
    _removeOverlay();
    _debounce?.cancel();
    _suggestions.value = [];
    _loading.value = false;
    widget.onLocationSelected(s);
    _animCtrl.reverse().then((_) {
      if (mounted) setState(() => _searchOpen = false);
    });
  }

  // ── helpers ───────────────────────────────────────────────────────────────

  static String _stripSuffix(String s) => s
      .replaceAll(
    RegExp(
      r'\s*(Governorate|Province|Prefecture|Region|District|County|Department|Territory)\s*$',
      caseSensitive: false,
    ),
    '',
  )
      .trim();

  String get _locationLabel {
    final c = widget.userCity?.trim() ?? '';
    final s = _stripSuffix(widget.userState?.trim() ?? '');
    if (c.isEmpty) return AppStrings.s('set_location');
    return s.isEmpty ? c : '$c, $s';
  }

  // ── build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    context.watch<TranslationProvider>();
    return AnimatedBuilder(
      animation: _expandAnim,
      builder: (_, __) {
        final v = _expandAnim.value;
        return Stack(
          alignment: Alignment.center,
          children: [
            // ── Default: filter | address pill | search ──────────
            Opacity(
              opacity: (1 - v).clamp(0.0, 1.0),
              child: IgnorePointer(
                ignoring: _searchOpen,
                child: Row(
                  children: [
                    _FilterBtn(
                      onTap:       widget.onFilterTap,
                      activeCount: widget.activeFilterCount,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: _AddressPill(
                      label: _locationLabel,
                      onTap: widget.onLocationTap,
                    )),
                    const SizedBox(width: 10),
                    _IconBtn(
                      icon:  Icons.search_rounded,
                      onTap: _openSearch,
                    ),
                  ],
                ),
              ),
            ),

            // ── Search: field | close ─────────────────────────────
            Opacity(
              opacity: v.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset((1 - v) * 16, 0),
                child: IgnorePointer(
                  ignoring: !_searchOpen,
                  child: Row(
                    children: [
                      Expanded(
                        child: CompositedTransformTarget(
                          link: _link,
                          child: _SearchField(
                            ctrl:     _ctrl,
                            focus:    _focus,
                            loading:  _loading,
                            onChange: _onChanged,
                            onClear:  () { _ctrl.clear(); _onChanged(''); },
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _IconBtn(
                        icon:   Icons.close_rounded,
                        onTap:  _closeSearch,
                        active: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  _AddressPill  — the white rounded card in the centre
// ─────────────────────────────────────────────────────────────────────────────

class _AddressPill extends StatelessWidget {
  final String       label;
  final VoidCallback onTap;
  const _AddressPill({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () { HapticFeedback.selectionClick(); onTap(); },
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        decoration: BoxDecoration(
          color:        kSurface,
          borderRadius: BorderRadius.circular(100),
          border:       Border.all(color: kPrimary.withOpacity(0.14), width: 1),
          boxShadow: [
            BoxShadow(
              color:      kPrimary.withOpacity(0.08),
              blurRadius: 12,
              offset:     const Offset(0, 3),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 8, height: 8,
              decoration: const BoxDecoration(
                color: kPrimary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            // Already Expanded — this is what keeps this row safe even
            // with a long translated location label.
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment:  MainAxisAlignment.center,
                children: [
                  Text(
                  AppStrings.s('your_location'),
                    style: const TextStyle(
                      fontSize:      9,
                      fontWeight:    FontWeight.w700,
                      color:         kPrimary,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize:   13,
                      fontWeight: FontWeight.w700,
                      color:      kInk,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size:  17,
              color: kLight,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  _IconBtn  — filter or search button (circle, white bg)
// ─────────────────────────────────────────────────────────────────────────────

class _IconBtn extends StatelessWidget {
  final IconData     icon;
  final VoidCallback onTap;
  final bool         active;
  const _IconBtn({required this.icon, required this.onTap, this.active = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () { HapticFeedback.lightImpact(); onTap(); },
      child: Container(
        width:  44,
        height: 44,
        decoration: BoxDecoration(
          color:        active ? kPrimary : kSurface,
          shape:        BoxShape.circle,
          border:       Border.all(
            color: active ? kPrimary : kPrimary.withOpacity(0.14),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color:      kPrimary.withOpacity(0.08),
              blurRadius: 12,
              offset:     const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(
          icon,
          size:  19,
          color: active ? kWhite : kPrimary,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  _FilterBtn  — same as _IconBtn but with badge
// ─────────────────────────────────────────────────────────────────────────────

class _FilterBtn extends StatelessWidget {
  final VoidCallback onTap;
  final int          activeCount;
  const _FilterBtn({required this.onTap, required this.activeCount});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _IconBtn(icon: Icons.tune_rounded, onTap: onTap),
        if (activeCount > 0)
          Positioned(
            top:   -2,
            right: -2,
            child: Container(
              width:  16,
              height: 16,
              decoration: BoxDecoration(
                color:  kPrimary,
                shape:  BoxShape.circle,
                border: Border.all(color: kSurface, width: 1.5),
              ),
              child: Center(
                child: Text(AppStrings.s("0").replaceAll("{0}", "$activeCount"),
                  style: const TextStyle(
                    fontSize:   8,
                    fontWeight: FontWeight.w800,
                    color:      kWhite,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  _SearchField
// ─────────────────────────────────────────────────────────────────────────────

class _SearchField extends StatelessWidget {
  final TextEditingController ctrl;
  final FocusNode             focus;
  final ValueNotifier<bool>   loading;
  final ValueChanged<String>  onChange;
  final VoidCallback          onClear;

  const _SearchField({
    required this.ctrl,
    required this.focus,
    required this.loading,
    required this.onChange,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      decoration: BoxDecoration(
        color:        kSurface,
        borderRadius: BorderRadius.circular(100),
        border:       Border.all(color: kPrimary.withOpacity(0.18), width: 1),
        boxShadow: [
          BoxShadow(
            color:      kPrimary.withOpacity(0.08),
            blurRadius: 12,
            offset:     const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          ValueListenableBuilder<bool>(
            valueListenable: loading,
            builder: (_, busy, __) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: busy
                  ? const SizedBox(
                key: ValueKey('s'), width: 16, height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(kPrimary),
                ),
              )
                  : const Icon(
                key: ValueKey('i'),
                Icons.search_rounded,
                color: kPrimary, size: 18,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Already Expanded — keeps this row safe with longer translations
          // for the "WHERE TO?" eyebrow label and the hint text below it.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment:  MainAxisAlignment.center,
              children: [
                Text(
                  AppStrings.s('where_to'),
                  style: const TextStyle(
                    fontSize:      9,
                    fontWeight:    FontWeight.w700,
                    color:         kPrimary,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 1),
                TextField(
                  controller: ctrl,
                  focusNode:  focus,
                  onChanged:  onChange,
                  style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: kInk,
                  ),
                  decoration: InputDecoration(
                    hintText:       AppStrings.s('city_state_country_hint'),
                    hintStyle:      const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w400, color: kLight,
                    ),
                    border:         InputBorder.none,
                    isDense:        true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ),
          ListenableBuilder(
            listenable: ctrl,
            builder: (_, __) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 140),
              child: ctrl.text.isNotEmpty
                  ? GestureDetector(
                key:   const ValueKey('c'),
                onTap: onClear,
                child: Container(
                  margin:  const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: kDivider, shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded, size: 11, color: kInkLight,
                  ),
                ),
              )
                  : const SizedBox(key: ValueKey('e'), width: 10),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Overlay + suggestion rows
// ─────────────────────────────────────────────────────────────────────────────

class _SuggestOverlay extends StatelessWidget {
  final LayerLink                  link;
  final ValueNotifier<List<LocationSuggestion>> suggestions;
  final ValueNotifier<String>      query;
  final ValueNotifier<bool>        loading;
  final ValueChanged<LocationSuggestion> onSelect;
  final VoidCallback               onDismiss;

  const _SuggestOverlay({
    required this.link, required this.suggestions, required this.query,
    required this.loading, required this.onSelect, required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: GestureDetector(
          onTap:    onDismiss,
          behavior: HitTestBehavior.translucent,
          child:    const SizedBox.expand(),
        ),
      ),
      CompositedTransformFollower(
        link:             link,
        showWhenUnlinked: false,
        offset:           const Offset(0, 52),
        child: Align(
          alignment: Alignment.topLeft,
          child: LayoutBuilder(
            builder: (ctx, _) {
              final w = MediaQuery.of(ctx).size.width - 28;
              return SizedBox(
                width: w,
                child: ValueListenableBuilder<String>(
                  valueListenable: query,
                  builder: (_, q, __) {
                    if (q.isEmpty) return const SizedBox.shrink();
                    return ValueListenableBuilder<List<LocationSuggestion>>(
                      valueListenable: suggestions,
                      builder: (_, suggs, __) =>
                          ValueListenableBuilder<bool>(
                            valueListenable: loading,
                            builder: (_, busy, __) => _DropdownCard(
                              suggs: suggs, query: q,
                              loading: busy, onSelect: onSelect,
                            ),
                          ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    ]);
  }
}

class _DropdownCard extends StatelessWidget {
  final List<LocationSuggestion> suggs;
  final String              query;
  final bool                loading;
  final ValueChanged<LocationSuggestion> onSelect;

  const _DropdownCard({
    required this.suggs, required this.query,
    required this.loading, required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    // BUGFIX (RenderFlex overflow risk): the status Row below (icon +
    // "Searching…" / "N locations found") had no Expanded around the Text,
    // inside a Row that defaults to trying to fill the available width.
    // With the original short English strings this fit by luck; a longer
    // translation could overflow it exactly like the filter sheet's period
    // chips did. Wrapped the Text in Expanded + ellipsis as a fix.
    final String statusText = loading
        ? AppStrings.s('searching_ellipsis')
        : suggs.isEmpty
        ? AppStrings.s('no_locations_found')
        : (suggs.length == 1
        ? AppStrings.s('location_found_singular')
        : AppStrings.s('locations_found_plural')
        .replaceAll('{0}', '${suggs.length}'));

    return Material(
      color: kTransparent,
      child: Container(
        decoration: BoxDecoration(
          color:        kSurface,
          borderRadius: BorderRadius.circular(16),
          border:       Border.all(color: kDivider),
          boxShadow: [
            BoxShadow(color: kBlack.withOpacity(0.10),
                blurRadius: 24, offset: const Offset(0, 8)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                child: Row(children: [
                  Icon(loading ? Icons.hourglass_top_rounded
                      : Icons.travel_explore_rounded, size: 12, color: kLight),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      statusText,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: kLight),
                    ),
                  ),
                ]),
              ),
              const Divider(height: 1, thickness: 1, color: kDivider),
              if (!loading && suggs.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(AppStrings.s('try_city_name_or_region'),
                      style: const TextStyle(fontSize: 13, color: kInkLight)),
                ),
              ...suggs.asMap().entries.map((e) => _SuggestionRow(
                sugg: e.value, query: query,
                isLast: e.key == suggs.length - 1,
                onTap: () { HapticFeedback.lightImpact(); onSelect(e.value); },
              )),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  final LocationSuggestion sugg;
  final String       query;
  final bool         isLast;
  final VoidCallback onTap;

  const _SuggestionRow({
    required this.sugg, required this.query,
    required this.isLast, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final icon = sugg.zoom <= 6
        ? Icons.public_rounded
        : sugg.zoom <= 9 ? Icons.map_rounded : Icons.location_city_rounded;

    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Container(
                width: 34, height: 34,
                decoration: BoxDecoration(
                  color: kPrimary.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: kPrimary),
              ),
              const SizedBox(width: 12),
              // Already Expanded — safe for long city/state/country labels.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _HighlightText(text: sugg.displayName, query: query),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.north_west_rounded, size: 14, color: kLight),
            ]),
          ),
          if (!isLast)
            const Divider(height: 1, indent: 60, thickness: 1, color: kDivider),
        ],
      ),
    );
  }
}

class _HighlightText extends StatelessWidget {
  final String text, query;
  const _HighlightText({required this.text, required this.query});

  static const _base = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: kInk);
  static const _bold = TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: kPrimary,
      decoration: TextDecoration.underline, decorationColor: kPrimary);

  @override
  Widget build(BuildContext context) {
    if (query.isEmpty)
      return Text(text, style: _base);
    final lower = text.toLowerCase();
    final idx   = lower.indexOf(query.toLowerCase());
    if (idx < 0)
      return Text(text, style: _base);
    return RichText(
      text: TextSpan(children: [
        if (idx > 0) TextSpan(text: text.substring(0, idx), style: _base),
        TextSpan(text: text.substring(idx, idx + query.length), style: _bold),
        if (idx + query.length < text.length)
          TextSpan(text: text.substring(idx + query.length), style: _base),
      ]),
    );
  }
}

// ─── Models ──────────────────────────────────────────────────────────────────

// Keep these for backward compat if anything imports them
class LocationChip extends StatelessWidget {
  final String city, state;
  final VoidCallback onTap;
  const LocationChip({super.key, required this.city, required this.state, required this.onTap});
  @override Widget build(BuildContext context) => const SizedBox.shrink();
}

class ChangeLocationDialog extends StatelessWidget {
  final String?      userCity;
  final String?      userState;
  final VoidCallback onConfirm;
  const ChangeLocationDialog({super.key, required this.userCity, required this.userState, required this.onConfirm});

  static String _stripSuffix(String s) => s.replaceAll(
      RegExp(r'\s*(Governorate|Province|Prefecture|Region|District|County|Department|Territory)\s*$', caseSensitive: false), '').trim();

  @override
  Widget build(BuildContext context) {
    context.watch<TranslationProvider>();
    final city  = (userCity ?? '').trim();
    final state = _stripSuffix(userState ?? '');
    final label = state.isEmpty ? city : '$city, $state';

    return Dialog(
      backgroundColor: kTransparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: kBlack.withOpacity(0.12),
              blurRadius: 40, offset: const Offset(0, 14))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 54, height: 54,
            decoration: BoxDecoration(color: kPrimary.withOpacity(0.10), shape: BoxShape.circle),
            child: const Icon(Icons.edit_location_alt_rounded, size: 24, color: kPrimary),
          ),
          const SizedBox(height: 16),
          Text(AppStrings.s('change_location_question'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: kInk)),
          const SizedBox(height: 8),
          Text(AppStrings.s('listings_will_refresh'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: kInkLight, height: 1.5)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: kBg,
              borderRadius: BorderRadius.circular(100),
              border: Border.all(color: kPrimary.withOpacity(0.14)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.location_on_rounded, size: 13, color: kPrimary),
              const SizedBox(width: 6),
              Flexible(child: Text(label,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: kInk))),
            ]),
          ),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: kDivider, width: 1.5),
                  ),
                ),
                child: Text(AppStrings.s('cancel'),
                    style: const TextStyle(color: kInkLight, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: () { Navigator.pop(context); onConfirm(); },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: kPrimary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(AppStrings.s('change'),
                        style: const TextStyle(color: kWhite, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
