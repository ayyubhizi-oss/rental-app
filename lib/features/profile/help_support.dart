// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../translation/App Strings.dart';
// ─── Design Tokens ────────────────────────────────────────────────────────────
const _kPrimary   = kPrimary;
const _kTeal      = kTeal;
const _kBg        = kColorFFF4F5FB;
const _kCard      = kWhite;
const _kDark      = kColorFF1B2838;

// ─── Help & Support Page ──────────────────────────────────────────────────────

class HelpSupportPage extends StatefulWidget {
  const HelpSupportPage({Key? key}) : super(key: key);

  @override
  State<HelpSupportPage> createState() => _HelpSupportPageState();
}

class _HelpSupportPageState extends State<HelpSupportPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  final _searchCtrl = TextEditingController();
  String _query = '';
  int? _expandedFaq;

  static const _faqs = [
    _Faq(
      q: 'How do I create a listing?',
      a:
      'Tap the "+" button on the home screen, choose your listing type (house, car, or garage), fill in the details and upload photos. Your listing goes live instantly after submission.',
      icon: Icons.add_home_rounded,
    ),
    _Faq(
      q: 'How do I contact a landlord?',
      a:
      'Open any listing and tap "Contact Owner". You can send a message or call directly. Make sure you\'re signed in to use the messaging feature.',
      icon: Icons.contact_phone_rounded,
    ),
    _Faq(
      q: 'Can I edit or delete my listing?',
      a:
      'Yes. Go to Profile → My Listings, tap the listing you want to change, then select Edit or Delete from the options menu.',
      icon: Icons.edit_note_rounded,
    ),
    _Faq(
      q: 'How does the favorites system work?',
      a:
      'Tap the heart icon on any listing to save it. Find all your saved listings in Profile → Favorites. Favorites are synced to your account.',
      icon: Icons.favorite_rounded,
    ),
    _Faq(
      q: 'Is my personal data safe?',
      a:
      'Absolutely. We use Firebase Authentication and Firestore with strict security rules. Your data is encrypted in transit and at rest. We never sell your data.',
      icon: Icons.shield_rounded,
    ),
    _Faq(
      q: 'How do I reset my password?',
      a:
      'On the login screen, tap "Forgot Password" and enter your email. You\'ll receive a reset link within a few minutes. Check your spam folder if it doesn\'t arrive.',
      icon: Icons.lock_reset_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();

    _searchCtrl.addListener(() {
      setState(() => _query = _searchCtrl.text.toLowerCase());
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<_Faq> get _filteredFaqs => _query.isEmpty
      ? _faqs
      : _faqs
      .where((f) =>
  f.q.toLowerCase().contains(_query) ||
      f.a.toLowerCase().contains(_query))
      .toList();

  void _showToast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        backgroundColor: _kPrimary,
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildAppBar(),
          SliverToBoxAdapter(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      floating: false,
      elevation: 0,
      backgroundColor: _kPrimary,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded, color: kWhite),
        onPressed: () => Navigator.pop(context),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: _AppBarBg(ctrl: _ctrl),
      ),
    );
  }

  Widget _buildBody() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          _buildSearchBar(),
          const SizedBox(height: 28),
          _buildContactSection(),
          const SizedBox(height: 28),
          _buildFaqSection(),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  // ─── Search ────────────────────────────────────────────────────────────────

  Widget _buildSearchBar() {
    return _FadeSlide(
      ctrl: _ctrl,
      delay: 0.0,
      child: Container(
        decoration: BoxDecoration(
          color: _kCard,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: _kPrimary.withOpacity(0.08),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: TextField(
          controller: _searchCtrl,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: _kDark,
          ),
          decoration: InputDecoration(
            hintText: AppStrings.s("search_faqs"),
            hintStyle: TextStyle(
              color: kGrey400,
              fontWeight: FontWeight.w500,
            ),
            prefixIcon: Padding(
              padding: const EdgeInsets.all(14),
              child: Icon(Icons.search_rounded,
                  color: _kPrimary.withOpacity(0.7), size: 22),
            ),
            suffixIcon: _query.isNotEmpty
                ? IconButton(
              icon: Icon(Icons.clear_rounded,
                  color: kGrey400, size: 20),
              onPressed: () {
                _searchCtrl.clear();
                setState(() => _query = '');
              },
            )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 18),
          ),
        ),
      ),
    );
  }

  // ─── Contact ───────────────────────────────────────────────────────────────

  Widget _buildContactSection() {
    return _FadeSlide(
      ctrl: _ctrl,
      delay: 0.1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(
              icon: Icons.headset_mic_rounded, label: AppStrings.s("contact_us")),
          const SizedBox(height: 14),
          _ContactCard(
            icon: Icons.feedback_outlined,
            label: AppStrings.s("send_feedback"),
            value: AppStrings.s("describe_your_issue_or_suggestion"),
            gradientColors: [_kPrimary, _kTeal],
            onTap: _showReportSheet,
          ),
        ],
      ),
    );
  }

  // ─── FAQ ───────────────────────────────────────────────────────────────────

  Widget _buildFaqSection() {
    final faqs = _filteredFaqs;

    return _FadeSlide(
      ctrl: _ctrl,
      delay: 0.2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(
              icon: Icons.quiz_outlined, label: AppStrings.s("frequently_asked")),
          const SizedBox(height: 14),
          if (faqs.isEmpty)
            _EmptySearch(query: _query)
          else
            Container(
              decoration: BoxDecoration(
                color: _kCard,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: _kPrimary.withOpacity(0.06),
                    blurRadius: 24,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Column(
                  children: List.generate(faqs.length, (i) {
                    final faq     = faqs[i];
                    final isLast  = i == faqs.length - 1;
                    final isOpen  = _expandedFaq == i;

                    return Column(
                      children: [
                        _FaqTile(
                          faq: faq,
                          isOpen: isOpen,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() =>
                            _expandedFaq = isOpen ? null : i);
                          },
                        ),
                        if (!isLast)
                          Divider(
                            height: 1,
                            color: kGrey100,
                            indent: 20,
                            endIndent: 20,
                          ),
                      ],
                    );
                  }),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showReportSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: kTransparent,
      builder: (sheetContext) => _ReportSheet(
        onSubmit: (category, message) async {
          final user = FirebaseAuth.instance.currentUser;
          if (user == null) {
            throw StateError(AppStrings.s('feedback_sign_in_required'));
          }

          await FirebaseFirestore.instance.collection('reports').add({
            // Keep the report schema compatible with listing reports while
            // marking this document clearly as app feedback.
            'listingId': 'app',
            'listingType': 'app',
            'reportType': 'support_feedback',
            'reportedBy': user.uid,
            'reason': category,
            'details': message,
            'createdAt': FieldValue.serverTimestamp(),
            'status': 'pending',
          });

          if (!sheetContext.mounted) return;
          Navigator.pop(sheetContext);
          _showToast(AppStrings.s('feedback_submitted'));
        },
      ),
    );
  }
}

// ─── AppBar Background ────────────────────────────────────────────────────────

class _AppBarBg extends StatelessWidget {
  final AnimationController ctrl;
  const _AppBarBg({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_kPrimary, _kTeal],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          // Decorative blobs
          Positioned(right: -40, top: -40,
              child: _Blob(size: 200, opacity: 0.08)),
          Positioned(left: 20, bottom: -30,
              child: _Blob(size: 120, opacity: 0.06)),
          Positioned(right: 80, bottom: 10,
              child: _Blob(size: 60, opacity: 0.10)),

          // Content
          Positioned.fill(
            child: SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AnimatedBuilder(
                    animation: ctrl,
                    builder: (_, child) => Opacity(
                      opacity: ctrl.value.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, 20 * (1 - ctrl.value)),
                        child: child,
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: kWhite.withOpacity(0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.headset_mic_rounded,
                              color: kWhite, size: 36),
                        ),
                        const SizedBox(height: 12),
                        Text(AppStrings.s("help_support"),
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: kWhite,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(AppStrings.s("we_re_here_to_help_you_24_7"),
                          style: TextStyle(
                            fontSize: 13,
                            color: kWhite.withOpacity(0.75),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Contact Card ─────────────────────────────────────────────────────────────

class _ContactCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final List<Color> gradientColors;
  final VoidCallback onTap;

  const _ContactCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.gradientColors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _kCard,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: gradientColors[0].withOpacity(0.12),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gradientColors),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: kWhite, size: 20),
            ),
            const SizedBox(height: 14),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: _kDark,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: kGrey500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── FAQ Tile ─────────────────────────────────────────────────────────────────

class _FaqTile extends StatelessWidget {
  final _Faq faq;
  final bool isOpen;
  final VoidCallback onTap;

  const _FaqTile({
    required this.faq,
    required this.isOpen,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      color: isOpen ? _kPrimary.withOpacity(0.02) : kTransparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isOpen
                          ? _kPrimary.withOpacity(0.12)
                          : kGrey100,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      faq.icon,
                      size: 16,
                      color: isOpen ? _kPrimary : kGrey500,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      faq.q,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isOpen ? _kPrimary : _kDark,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: isOpen ? _kPrimary : kGrey400,
                      size: 22,
                    ),
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                child: isOpen
                    ? Padding(
                  padding: const EdgeInsets.only(top: 14, left: 44),
                  child: Text(
                    faq.a,
                    style: TextStyle(
                      fontSize: 13,
                      color: kGrey600,
                      height: 1.7,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Empty Search ─────────────────────────────────────────────────────────────

class _EmptySearch extends StatelessWidget {
  final String query;
  const _EmptySearch({required this.query});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded,
              size: 48, color: _kPrimary.withOpacity(0.3)),
          const SizedBox(height: 14),
          Text(AppStrings.s("no_results_for_query").replaceAll("{0}", "$query"),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: kGrey600,
            ),
          ),
          const SizedBox(height: 6),
          Text(AppStrings.s("try_different_keywords_or_contact_us_direc"),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13, color: kGrey400, height: 1.5),
          ),
        ],
      ),
    );
  }
}

// ─── Report Bottom Sheet ──────────────────────────────────────────────────────

class _ReportSheet extends StatefulWidget {
  final Future<void> Function(String category, String message) onSubmit;
  const _ReportSheet({required this.onSubmit});

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _ctrl = TextEditingController();
  int _selected = 0;
  bool _isSubmitting = false;
  String? _errorMessage;

  List<String> get _types => [
        AppStrings.s('bug_report'),
        AppStrings.s('suggestion'),
        AppStrings.s('other'),
      ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final message = _ctrl.text.trim();
    if (message.isEmpty) {
      setState(() =>
          _errorMessage = AppStrings.s('feedback_message_required'));
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await widget.onSubmit(_types[_selected], message);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = error is StateError
            ? error.message.toString()
            : AppStrings.s('feedback_submit_failed');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: EdgeInsets.only(bottom: bottom),
      decoration: const BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: kGrey200,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(AppStrings.s("send_feedback"),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: _kDark,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 20),
            // Type selector
            Row(
              children: List.generate(_types.length, (i) {
                final sel = _selected == i;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selected = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: EdgeInsets.only(right: i < 2 ? 8 : 0),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        gradient: sel
                            ? const LinearGradient(
                            colors: [_kPrimary, _kTeal])
                            : null,
                        color: sel ? null : kGrey100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          _types[i],
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: sel ? kWhite : kGrey600,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),
            // Text field
            TextField(
              controller: _ctrl,
              maxLines: 5,
              onChanged: (_) {
                if (_errorMessage != null) {
                  setState(() => _errorMessage = null);
                }
              },
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: _kDark,
              ),
              decoration: InputDecoration(
                hintText: AppStrings.s("describe_your_issue_or_suggestion"),
                hintStyle: TextStyle(
                  color: kGrey400,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                filled: true,
                fillColor: kColorFFF4F5FB,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                  const BorderSide(color: _kPrimary, width: 1.5),
                ),
                contentPadding: const EdgeInsets.all(16),
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: const TextStyle(color: kColorFFFF5252, fontSize: 12),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [_kPrimary, _kTeal]),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: _kPrimary.withOpacity(0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  color: kTransparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _isSubmitting ? null : () {
                      HapticFeedback.mediumImpact();
                      _submit();
                    },
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: kWhite,
                                ),
                              )
                            : Text(AppStrings.s("submit_feedback"),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: kWhite,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Shared Helpers ───────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  const _SectionLabel({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [_kPrimary, _kTeal]),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, color: kWhite, size: 14),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: _kDark,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }
}

class _FadeSlide extends StatelessWidget {
  final AnimationController ctrl;
  final double delay;
  final Widget child;

  const _FadeSlide({
    required this.ctrl,
    required this.delay,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctrl,
      builder: (_, c) {
        final t = ((ctrl.value - delay) / (1.0 - delay)).clamp(0.0, 1.0);
        final curve = Curves.easeOutCubic.transform(t);
        return Opacity(
          opacity: curve,
          child: Transform.translate(
              offset: Offset(0, 24 * (1 - curve)), child: c),
        );
      },
      child: child,
    );
  }
}

class _Blob extends StatelessWidget {
  final double size;
  final double opacity;
  const _Blob({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: kWhite.withOpacity(opacity),
      shape: BoxShape.circle,
    ),
  );
}

// ─── Data Model ───────────────────────────────────────────────────────────────

class _Faq {
  final String q;
  final String a;
  final IconData icon;
  const _Faq({required this.q, required this.a, required this.icon});
}
