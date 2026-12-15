// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';
// lib/features/listings/widgets/listing_step_progress.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../translation/App Strings.dart';

// Export PhoneFieldState so add_listing_page.dart can hide it cleanly
export 'listing_form_fields.dart' show PhoneFieldState;

// ─── Tokens ───────────────────────────────────────────────────────────────────

const _kPrimary = kPrimary;
const _kTeal    = kTeal;
const _kGold    = kGold;
const _kSuccess = kColorFF10B981;
const _kMuted   = kColorFF8B87A8;
const _kBorder  = kDivider;
const _kBg      = kColorFFF6F5FF;
const _kInk     = kInk;

const _kGradient = LinearGradient(
  colors: [_kPrimary, _kTeal],
  begin: Alignment.centerLeft,
  end:   Alignment.centerRight,
);

// ─── Step metadata ─────────────────────────────────────────────────────────────

class _StepMeta {
  final String   label;
  final IconData icon;
  final Color    color;
  const _StepMeta(this.label, this.icon, this.color);
}

const _kSteps = [
  _StepMeta('Basic Info', Icons.edit_note_rounded,      _kPrimary),
  _StepMeta('Details',    Icons.list_alt_rounded,       _kTeal),
  _StepMeta('Photos',     Icons.camera_alt_rounded,     _kGold),
];

// ═══════════════════════════════════════════════════════════════════════════════
//  ListingStepProgress
// ═══════════════════════════════════════════════════════════════════════════════

class ListingStepProgress extends StatelessWidget {
  final int currentStep;
  final List<_StepMeta> steps;

  const ListingStepProgress({
    super.key,
    required this.currentStep,
    this.steps = _kSteps,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color:        kWhite,
        borderRadius: BorderRadius.circular(20),
        border:       Border.all(color: _kBorder, width: 0.5),
        boxShadow: [BoxShadow(
          color: _kPrimary.withOpacity(0.05),
          blurRadius: 16, offset: const Offset(0, 4),
        )],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StepTrack(currentStep: currentStep, steps: steps),
            const SizedBox(height: 18),
            _ProgressBar(current: currentStep, total: steps.length),
            const SizedBox(height: 8),
            _ProgressFooter(current: currentStep, steps: steps),
          ],
        ),
      ),
    );
  }
}

// ─── Step track ───────────────────────────────────────────────────────────────

class _StepTrack extends StatelessWidget {
  final int currentStep;
  final List<_StepMeta> steps;
  const _StepTrack({required this.currentStep, required this.steps});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < steps.length; i++) ...[
          _StepBubble(
            index:       i,
            meta:        steps[i],
            currentStep: currentStep,
          ),
          if (i < steps.length - 1)
            _Connector(active: currentStep > i),
        ],
      ],
    );
  }
}

// ─── Bubble ───────────────────────────────────────────────────────────────────

class _StepBubble extends StatelessWidget {
  final int       index;
  final _StepMeta meta;
  final int       currentStep;

  const _StepBubble({
    required this.index,
    required this.meta,
    required this.currentStep,
  });

  @override
  Widget build(BuildContext context) {
    final isDone    = currentStep > index;
    final isCurrent = currentStep == index;

    return Expanded(
      child: Semantics(
        label: '${meta.label}, '
            '${isDone ? 'completed' : isCurrent ? 'current step' : 'upcoming'}',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PulseRing(
              active: isCurrent,
              color:  meta.color,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,   // ✅ no overshoot, no negative interpolation
            width: 46, height: 46,
            decoration: BoxDecoration(
              gradient: isDone ? _kGradient : null,
              color: !isDone ? (isCurrent ? meta.color : kWhite) : null,
              shape: BoxShape.circle,
              border: Border.all(
                color: (isDone || isCurrent) ? kTransparent : _kBorder,
                width: 1.5,
              ),
              boxShadow: (isDone || isCurrent) ? [BoxShadow(
                color: meta.color.withOpacity(0.30),
                blurRadius: 10, offset: const Offset(0, 3),
              )] : [],
            ),
            child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: isDone
                        ? const Icon(Icons.check_rounded,
                        key: ValueKey('done'),
                        color: kWhite, size: 18)
                        : Icon(meta.icon,
                        key: ValueKey(index),
                        color: isCurrent ? kWhite : _kMuted,
                        size: 20),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize:   11,
                fontWeight: isCurrent
                    ? FontWeight.w700 : FontWeight.w500,
                color: isDone
                    ? _kSuccess
                    : isCurrent
                    ? meta.color : _kMuted,
              ),
              child: Text(meta.label, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Pulse ring ───────────────────────────────────────────────────────────────

class _PulseRing extends StatefulWidget {
  final bool   active;
  final Color  color;
  final Widget child;
  const _PulseRing(
      {required this.active, required this.color, required this.child});

  @override
  State<_PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<_PulseRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double>   _scale;
  late final Animation<double>   _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 1600),
    );
    _scale   = Tween(begin: 1.0, end: 1.65)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _opacity = Tween(begin: 0.50, end: 0.0)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    if (widget.active) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(_PulseRing old) {
    super.didUpdateWidget(old);
    if (widget.active && !_ctrl.isAnimating) _ctrl.repeat();
    if (!widget.active && _ctrl.isAnimating)  _ctrl.stop();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Stack(alignment: Alignment.center, children: [
      if (widget.active)
        AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => Transform.scale(
            scale: _scale.value,
            child: Container(
              width: 46, height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: widget.color.withOpacity(_opacity.value),
                  width: 2,
                ),
              ),
            ),
          ),
        ),
      widget.child,
    ]);
  }
}

// ─── Connector ────────────────────────────────────────────────────────────────

class _Connector extends StatelessWidget {
  final bool active;
  const _Connector({required this.active});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 32),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: Stack(children: [
            Container(height: 2, color: _kBorder),
            TweenAnimationBuilder<double>(
              tween: Tween(end: active ? 1.0 : 0.0),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOut,
              builder: (_, v, __) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v,
                child: Container(
                  height: 2,
                  decoration: const BoxDecoration(gradient: _kGradient),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
// ─── Progress bar ─────────────────────────────────────────────────────────────

class _ProgressBar extends StatelessWidget {
  final int current;
  final int total;
  const _ProgressBar({required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: TweenAnimationBuilder<double>(
        tween:    Tween(end: (current + 1) / total),
        duration: const Duration(milliseconds: 500),
        curve:    Curves.easeInOut,
        builder: (_, v, __) => Container(
          height: 4,
          decoration: BoxDecoration(
            color:        _kBorder,
            borderRadius: BorderRadius.circular(4),
          ),
          child: FractionallySizedBox(
            alignment:    Alignment.centerLeft,
            widthFactor:  v,
            child: Container(
              decoration: const BoxDecoration(
                gradient:     _kGradient,
                borderRadius: BorderRadius.all(Radius.circular(4)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Progress footer ──────────────────────────────────────────────────────────

class _ProgressFooter extends StatelessWidget {
  final int             current;
  final List<_StepMeta> steps;
  const _ProgressFooter({required this.current, required this.steps});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Current step label
        Row(children: [
          Container(
            width: 6, height: 6,
            decoration: BoxDecoration(
              color:  steps[current].color,
              shape:  BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(steps[current].label,
              style: TextStyle(
                fontSize:   11,
                fontWeight: FontWeight.w700,
                color:      steps[current].color,
              )),
        ]),
        // Step counter
      Text(AppStrings.s('ui_step_of')
              .replaceAll('{0}', '${current + 1}')
              .replaceAll('{1}', '${steps.length}'),
            style: const TextStyle(
              fontSize:   11,
              fontWeight: FontWeight.w500,
              color:      _kMuted,
            )),
      ],
    );
  }
}
