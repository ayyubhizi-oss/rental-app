// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import '../../translation/Translation Provider.dart';
import '../../translation/App Strings.dart';
import '../listings/booking/booking_service.dart';

// ─── Design Tokens ────────────────────────────────────────────────────────────
const _kPrimary = kPrimary;
const _kTeal = kTeal;
const _kBg = kColorFFF4F5FB;
const _kCard = kWhite;
const _kDark = kColorFF1B2838;

// ─── Language map: display name → {code, rtl} ────────────────────────────────
const _kLanguages = [
  {'name': 'English', 'code': 'en', 'rtl': false},
  {'name': 'Arabic', 'code': 'ar', 'rtl': true},
  {'name': 'French', 'code': 'fr', 'rtl': false},
  {'name': 'Spanish', 'code': 'es', 'rtl': false},
  {'name': 'Portuguese', 'code': 'pt', 'rtl': false},
  {'name': 'German', 'code': 'de', 'rtl': false},
  {'name': 'Russian', 'code': 'ru', 'rtl': false},
  {'name': 'Turkish', 'code': 'tr', 'rtl': false},
  {'name': 'Persian', 'code': 'fa', 'rtl': true},
  {'name': 'Urdu', 'code': 'ur', 'rtl': true},
  {'name': 'Hindi', 'code': 'hi', 'rtl': false},
  {'name': 'Chinese', 'code': 'zh', 'rtl': false},
  {'name': 'Japanese', 'code': 'ja', 'rtl': false},
  {'name': 'Korean', 'code': 'ko', 'rtl': false},
  {'name': 'Indonesian', 'code': 'id', 'rtl': false},
  {'name': 'Malay', 'code': 'ms', 'rtl': false},
  {'name': 'Italian', 'code': 'it', 'rtl': false},
  {'name': 'Dutch', 'code': 'nl', 'rtl': false},
  {'name': 'Polish', 'code': 'pl', 'rtl': false},
  {'name': 'Ukrainian', 'code': 'uk', 'rtl': false},
  {'name': 'Romanian', 'code': 'ro', 'rtl': false},
  {'name': 'Greek', 'code': 'el', 'rtl': false},
  {'name': 'Hebrew', 'code': 'he', 'rtl': true},
  {'name': 'Thai', 'code': 'th', 'rtl': false},
  {'name': 'Vietnamese', 'code': 'vi', 'rtl': false},
  {'name': 'Bengali', 'code': 'bn', 'rtl': false},
  {'name': 'Swahili', 'code': 'sw', 'rtl': false},
  {'name': 'Filipino', 'code': 'fil', 'rtl': false},
  {'name': 'Hungarian', 'code': 'hu', 'rtl': false},
  {'name': 'Czech', 'code': 'cs', 'rtl': false},
  {'name': 'Swedish', 'code': 'sv', 'rtl': false},
  {'name': 'Norwegian', 'code': 'no', 'rtl': false},
  {'name': 'Danish', 'code': 'da', 'rtl': false},
  {'name': 'Finnish', 'code': 'fi', 'rtl': false},
];

// ─── Settings Page ────────────────────────────────────────────────────────────

class SettingsPage extends StatefulWidget {
  const SettingsPage({Key? key}) : super(key: key);

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  // Toggles
  bool _pushNotifications = true;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _loadPrefs();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _pushNotifications = prefs.getBool('push_notif') ?? true;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Could not load settings: $error');
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showToast(AppStrings.s('settings_load_failed'), isError: true);
    }
  }

  Future<void> _savePref(String key, dynamic value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) await prefs.setBool(key, value);
    if (value is String) await prefs.setString(key, value);
  }

  Future<void> _setPushNotifications(bool value) async {
    HapticFeedback.selectionClick();
    final applied = await PushNotificationService.setEnabled(value);
    if (!mounted) return;
    if (!applied) {
      _showToast(AppStrings.s('push_permission_update_failed'), isError: true);
      return;
    }
    try {
      await _savePref('push_notif', value);
      if (!mounted) return;
      setState(() => _pushNotifications = value);
    } catch (error) {
      debugPrint('Could not save push preference: $error');
      await PushNotificationService.setEnabled(_pushNotifications);
      if (mounted) {
        _showToast(AppStrings.s('settings_save_failed'), isError: true);
      }
    }
  }

  // ─── Language picker ────────────────────────────────────────────────────────

  void _showLanguagePicker() {
    HapticFeedback.selectionClick();
    final tp = context.read<TranslationProvider>();
    showModalBottomSheet(
      context: context,
      backgroundColor: kTransparent,
      isScrollControlled: true,
      builder: (_) =>
          _LanguagePicker(currentCode: tp.langCode, onSelect: _changeLanguage),
    );
  }

  Future<void> _changeLanguage(Map<String, dynamic> lang) async {
    final tp = context.read<TranslationProvider>();
    if (lang['code'] == tp.langCode) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _LoadingDialog(
        message: 'Applying ${lang['name']}…',
        subtitle: AppStrings.s("translating_your_app_one_moment"),
      ),
    );

    try {
      await tp.changeLanguage(
        lang['code'] as String,
        lang['name'] as String,
        lang['rtl'] as bool,
      );
      if (mounted) {
        Navigator.of(context).pop(); // close loading
        _showToast('Language set to ${lang['name']} ✓');
      }
    } catch (_) {
      if (mounted) {
        Navigator.of(context).pop();
        _showToast('Failed to apply language. Try again.', isError: true);
      }
    }
  }

  // ─── Delete Account ─────────────────────────────────────────────────────────

  Future<void> _showDeleteAccountDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (confirmed != true || !mounted) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showToast(AppStrings.s('please_login'), isError: true);
      return;
    }
    // Authenticate before deleting records so a recent-login rejection cannot
    // leave a live account whose app data has already been erased.
    if (!await _reauthenticateForDeletion(user) || !mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _LoadingDialog(
        message: 'Deleting your account…',
        subtitle: AppStrings.s("this_may_take_a_few_seconds"),
      ),
    );

    try {
      final uid = user.uid;
      final db = FirebaseFirestore.instance;

      // Keep booking documents and their private contract subcollections as
      // rental history for the other participant. Deleting each listing parent
      // below intentionally leaves its booking mirror subcollection in place.
      for (final type in const ['houses', 'cars', 'garages']) {
        final listings = await db
            .collection(type)
            .where('userId', isEqualTo: uid)
            .get();
        for (final listing in listings.docs) {
          final viewers = await listing.reference.collection('viewers').get();
          for (final viewer in viewers.docs) {
            await viewer.reference.delete();
          }
          await listing.reference.delete();
        }
      }

      final chats = await db
          .collection('chats')
          .where('participants', arrayContains: uid)
          .get();
      for (final chat in chats.docs) {
        final msgs = await chat.reference.collection('messages').get();
        for (final msg in msgs.docs) await msg.reference.delete();
        await chat.reference.delete();
      }

      // Deleting a Firestore parent does not remove nested documents.
      for (final name in const ['notifications', 'payments']) {
        final nested = await db
            .collection('users')
            .doc(uid)
            .collection(name)
            .get();
        for (final doc in nested.docs) await doc.reference.delete();
      }
      final payerPayments = await db
          .collection('payments')
          .where('payerId', isEqualTo: uid)
          .get();
      final receiverPayments = await db
          .collection('payments')
          .where('receiverId', isEqualTo: uid)
          .get();
      final paymentDocs = {
        for (final doc in payerPayments.docs) doc.id: doc,
        for (final doc in receiverPayments.docs) doc.id: doc,
      }.values;
      for (final payment in paymentDocs) await payment.reference.delete();

      await db.collection('users').doc(uid).delete();
      await db.collection('publicProfiles').doc(uid).delete();
      await user.delete();

      if (mounted) {
        Navigator.of(context).pop();
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) Navigator.of(context).pop();
      _showToast('Error: ${e.message}', isError: true);
    } catch (_) {
      if (mounted) Navigator.of(context).pop();
      _showToast('Something went wrong. Please try again.', isError: true);
    }
  }

  Future<bool> _reauthenticateForDeletion(User user) async {
    final providers = user.providerData.map((p) => p.providerId).toSet();
    try {
      if (providers.contains('google.com')) {
        if (kIsWeb) {
          await user.reauthenticateWithPopup(GoogleAuthProvider());
        } else {
          final account = await GoogleSignIn().signIn();
          if (account == null) return false;
          final googleAuth = await account.authentication;
          final credential = GoogleAuthProvider.credential(
            accessToken: googleAuth.accessToken,
            idToken: googleAuth.idToken,
          );
          await user.reauthenticateWithCredential(credential);
        }
        return true;
      }

      if (!providers.contains('password') || user.email == null) {
        _showToast(
          AppStrings.s('reauthentication_provider_not_supported'),
          isError: true,
        );
        return false;
      }

      final passwordController = TextEditingController();
      final password = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(AppStrings.s('confirm_identity')),
          content: TextField(
            controller: passwordController,
            obscureText: true,
            decoration: InputDecoration(labelText: AppStrings.s('password')),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppStrings.s('cancel')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, passwordController.text),
              child: Text(AppStrings.s('confirm')),
            ),
          ],
        ),
      );
      passwordController.dispose();
      if (password == null) return false;
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: password),
      );
      return true;
    } on FirebaseAuthException catch (e) {
      _showToast(
        e.code == 'wrong-password'
            ? AppStrings.s('wrong_password_try_again')
            : (e.message ?? AppStrings.s('reauthentication_failed')),
        isError: true,
      );
      return false;
    } catch (_) {
      _showToast(AppStrings.s('reauthentication_failed'), isError: true);
      return false;
    }
  }

  // ─── Export Data ────────────────────────────────────────────────────────────

  Future<void> _exportData() async {
    _showToast('Preparing your data…');
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      final db = FirebaseFirestore.instance;

      final userDoc = await db.collection('users').doc(uid).get();
      final listings = <Map<String, dynamic>>[];
      for (final type in const ['houses', 'cars', 'garages']) {
        final snapshot = await db
            .collection(type)
            .where('userId', isEqualTo: uid)
            .get();
        listings.addAll(snapshot.docs.map((doc) => doc.data()));
      }
      final renterBookings = await db
          .collection('bookings')
          .where('renterId', isEqualTo: uid)
          .get();
      final ownerBookings = await db
          .collection('bookings')
          .where('ownerId', isEqualTo: uid)
          .get();
      final bookings = {
        for (final doc in renterBookings.docs) doc.id: doc,
        for (final doc in ownerBookings.docs) doc.id: doc,
      }.values.toList();

      final exportData = {
        'exportedAt': DateTime.now().toIso8601String(),
        'profile': userDoc.data() ?? {},
        'settings': {
          'pushNotifications': _pushNotifications,
          'language': context.read<TranslationProvider>().langName,
        },
        'listings': listings,
        'bookings': bookings.map((d) => d.data()).toList(),
      };

      final json = const JsonEncoder.withIndent('  ').convert(exportData);
      await Clipboard.setData(ClipboardData(text: json));
      if (mounted) _showToast('Data copied to clipboard!');
    } catch (_) {
      if (mounted)
        _showToast('Export failed. Please try again.', isError: true);
    }
  }

  void _showToast(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            msg,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? kColorFFFF5252 : _kPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 3),
        ),
      );
  }

  // ─── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildAppBar(),
          if (_isLoading)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator(color: _kPrimary)),
            )
          else
            SliverToBoxAdapter(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 180,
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
        background: _SettingsAppBarBg(ctrl: _ctrl),
      ),
    );
  }

  Widget _buildBody() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 28),
          _buildNotifications(),
          const SizedBox(height: 20),
          _buildAppearance(),
          const SizedBox(height: 20),
          _buildAccount(),
          const SizedBox(height: 20),
          _buildDangerZone(),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  // ─── Sections ───────────────────────────────────────────────────────────────

  Widget _buildNotifications() {
    return _SettingsGroup(
      ctrl: _ctrl,
      delay: 0.0,
      icon: Icons.notifications_outlined,
      title: AppStrings.s("notifications"),
      children: [
        _ToggleTile(
          icon: Icons.phone_android_rounded,
          label: AppStrings.s("push_notifications"),
          subtitle: AppStrings.s("alerts_on_your_device"),
          value: _pushNotifications,
          gradientColors: [_kPrimary, kColorFF8B85FF],
          onChanged: _setPushNotifications,
          isLast: true,
        ),
      ],
    );
  }

  Widget _buildAppearance() {
    final langName = context.watch<TranslationProvider>().langName;

    return _SettingsGroup(
      ctrl: _ctrl,
      delay: 0.1,
      icon: Icons.palette_outlined,
      title: AppStrings.s("appearance"),
      children: [
        InkWell(
          onTap: _showLanguagePicker,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [_kPrimary, _kTeal]),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.language_rounded,
                    color: kWhite,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.s("language"),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _kDark,
                          letterSpacing: 0.1,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        AppStrings.s("app_display_language"),
                        style: TextStyle(
                          fontSize: 12,
                          color: kGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _kPrimary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        langName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _kPrimary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: _kPrimary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAccount() {
    return _SettingsGroup(
      ctrl: _ctrl,
      delay: 0.4,
      icon: Icons.manage_accounts_outlined,
      title: AppStrings.s("account"),
      children: [
        _ActionTile(
          icon: Icons.lock_reset_rounded,
          label: AppStrings.s("change_password"),
          subtitle: AppStrings.s("send_a_reset_link_to_your_email"),
          gradientColors: [_kPrimary, kColorFF8B85FF],
          onTap: () async {
            final user = FirebaseAuth.instance.currentUser;
            if (user?.email != null) {
              try {
                await FirebaseAuth.instance.sendPasswordResetEmail(
                  email: user!.email!,
                );
                _showToast(AppStrings.s('password_reset_email_sent'));
              } on FirebaseAuthException catch (error) {
                debugPrint('Password reset failed: ${error.code}');
                _showToast(
                  AppStrings.s('password_reset_failed'),
                  isError: true,
                );
              } catch (error) {
                debugPrint('Password reset failed: $error');
                _showToast(
                  AppStrings.s('password_reset_failed'),
                  isError: true,
                );
              }
            } else {
              _showToast(
                AppStrings.s('password_reset_email_missing'),
                isError: true,
              );
            }
          },
        ),
        _ActionTile(
          icon: Icons.download_outlined,
          label: AppStrings.s("export_my_data"),
          subtitle: AppStrings.s("copy_your_data_to_clipboard"),
          gradientColors: [_kTeal, kColorFF45B7D1],
          onTap: _exportData,
          isLast: true,
        ),
      ],
    );
  }

  Widget _buildDangerZone() {
    return _FadeSlide(
      ctrl: _ctrl,
      delay: 0.5,
      child: Container(
        decoration: BoxDecoration(
          color: kRed50,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: kRed100, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: kRed100,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: kRed400,
                      size: 14,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    AppStrings.s("danger_zone"),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: kRed600,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: kRed100),
            _DangerTile(
              icon: Icons.delete_forever_rounded,
              label: AppStrings.s("delete_account_ee1b9a9"),
              subtitle: AppStrings.s("permanently_removes_all_your_data"),
              onTap: _showDeleteAccountDialog,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Language Picker Sheet ────────────────────────────────────────────────────

class _LanguagePicker extends StatefulWidget {
  final String currentCode;
  final Future<void> Function(Map<String, dynamic>) onSelect;

  const _LanguagePicker({required this.currentCode, required this.onSelect});

  @override
  State<_LanguagePicker> createState() => _LanguagePickerState();
}

class _LanguagePickerState extends State<_LanguagePicker> {
  final _search = TextEditingController();
  List<Map<String, dynamic>> _filtered = List.from(_kLanguages);
  String _flagEmoji(String code) {
    const flags = {
      'en': '🇬🇧',
      'ar': '🇸🇦',
      'fr': '🇫🇷',
      'es': '🇪🇸',
      'pt': '🇧🇷',
      'de': '🇩🇪',
      'ru': '🇷🇺',
      'tr': '🇹🇷',
      'fa': '🇮🇷',
      'ur': '🇵🇰',
      'hi': '🇮🇳',
      'zh': '🇨🇳',
      'ja': '🇯🇵',
      'ko': '🇰🇷',
      'id': '🇮🇩',
      'ms': '🇲🇾',
      'it': '🇮🇹',
      'nl': '🇳🇱',
      'pl': '🇵🇱',
      'uk': '🇺🇦',
      'ro': '🇷🇴',
      'el': '🇬🇷',
      'he': '🇮🇱',
      'th': '🇹🇭',
      'vi': '🇻🇳',
      'bn': '🇧🇩',
      'sw': '🇰🇪',
      'fil': '🇵🇭',
      'hu': '🇭🇺',
      'cs': '🇨🇿',
      'sv': '🇸🇪',
      'no': '🇳🇴',
      'da': '🇩🇰',
      'fi': '🇫🇮',
    };
    return flags[code] ?? '🌐';
  }

  void _onSearch(String q) {
    setState(() {
      _filtered = q.isEmpty
          ? List.from(_kLanguages)
          : _kLanguages
                .where(
                  (l) => (l['name'] as String).toLowerCase().contains(
                    q.toLowerCase(),
                  ),
                )
                .toList();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.80,
      decoration: const BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: Column(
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
          const SizedBox(height: 20),
          Text(
            AppStrings.s("select_language"),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: _kDark,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppStrings.s("translated_once_then_cached_on_device"),
            style: TextStyle(
              fontSize: 12,
              color: kGrey400,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),

          // Search bar
          TextField(
            controller: _search,
            onChanged: _onSearch,
            decoration: InputDecoration(
              hintText: AppStrings.s("search_language"),
              prefixIcon: const Icon(Icons.search_rounded, color: _kPrimary),
              suffixIcon: _search.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _search.clear();
                        _onSearch('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: kColorFFF4F5FB,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _kPrimary, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // List
          Expanded(
            child: _filtered.isEmpty
                ? Center(
                    child: Text(
                      AppStrings.s("no_language_found"),
                      style: TextStyle(color: kGrey400),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 32),
                    itemCount: _filtered.length,
                    itemBuilder: (_, i) {
                      final lang = _filtered[i];
                      final isSelected = lang['code'] == widget.currentCode;
                      return GestureDetector(
                        onTap: () {
                          Navigator.pop(context);
                          widget.onSelect(lang);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? const LinearGradient(
                                    colors: [_kPrimary, _kTeal],
                                  )
                                : null,
                            color: isSelected ? null : kColorFFF4F5FB,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: _kPrimary.withOpacity(0.25),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : [],
                          ),
                          child: Row(
                            children: [
                              // ← uses the shared function from language_detection_dialog.dart
                              Text(
                                _flagEmoji(lang['code'] as String),
                                style: const TextStyle(fontSize: 22),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      lang['name'] as String,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: isSelected ? kWhite : _kDark,
                                      ),
                                    ),
                                    Text(
                                      lang['rtl'] as bool
                                          ? 'Right-to-left'
                                          : 'Left-to-right',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isSelected
                                            ? kWhite.withOpacity(0.7)
                                            : kGrey400,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: kWhite,
                                  size: 22,
                                )
                              else
                                Icon(
                                  Icons.circle_outlined,
                                  color: kGrey300,
                                  size: 22,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
// ─── Settings Group ───────────────────────────────────────────────────────────

class _SettingsGroup extends StatelessWidget {
  final AnimationController ctrl;
  final double delay;
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _SettingsGroup({
    required this.ctrl,
    required this.delay,
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return _FadeSlide(
      ctrl: ctrl,
      delay: delay,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Row(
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
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _kDark,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: _kCard,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: _kPrimary.withOpacity(0.05),
                  blurRadius: 20,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Column(children: children),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Toggle Tile ──────────────────────────────────────────────────────────────

class _ToggleTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final bool value;
  final List<Color> gradientColors;
  final ValueChanged<bool> onChanged;
  final bool isLast;

  const _ToggleTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.gradientColors,
    required this.onChanged,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: value ? gradientColors : [kGrey200, kGrey300],
                  ),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: kWhite, size: 18),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _kDark,
                        letterSpacing: 0.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: kGrey500,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              _GradientSwitch(
                value: value,
                gradientColors: gradientColors,
                onChanged: onChanged,
              ),
            ],
          ),
        ),
        if (!isLast)
          Divider(height: 1, color: kGrey100, indent: 72, endIndent: 18),
      ],
    );
  }
}

// ─── Gradient Switch ──────────────────────────────────────────────────────────

class _GradientSwitch extends StatelessWidget {
  final bool value;
  final List<Color> gradientColors;
  final ValueChanged<bool> onChanged;

  const _GradientSwitch({
    required this.value,
    required this.gradientColors,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        width: 50,
        height: 28,
        decoration: BoxDecoration(
          gradient: value ? LinearGradient(colors: gradientColors) : null,
          color: value ? null : kGrey200,
          borderRadius: BorderRadius.circular(14),
          boxShadow: value
              ? [
                  BoxShadow(
                    color: gradientColors[0].withOpacity(0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [],
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.all(3),
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
              color: kWhite,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: kBlack12, blurRadius: 4, offset: Offset(0, 1)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Action Tile ──────────────────────────────────────────────────────────────

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final List<Color> gradientColors;
  final VoidCallback onTap;
  final bool isLast;

  const _ActionTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.gradientColors,
    required this.onTap,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: gradientColors),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: kWhite, size: 18),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _kDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: kGrey500,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: kGrey100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: kGrey400,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!isLast)
          Divider(height: 1, color: kGrey100, indent: 72, endIndent: 18),
      ],
    );
  }
}

// ─── Danger Tile ──────────────────────────────────────────────────────────────

class _DangerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  const _DangerTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
      onTap: () {
        HapticFeedback.heavyImpact();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: kRed100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: kRed400, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: kRed500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: kRed300,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: kRed300, size: 22),
          ],
        ),
      ),
    );
  }
}

// ─── Delete Account Dialog ────────────────────────────────────────────────────

class _DeleteAccountDialog extends StatelessWidget {
  const _DeleteAccountDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: kTransparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: kWhite,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: kRed50, shape: BoxShape.circle),
              child: Icon(
                Icons.delete_forever_rounded,
                color: kRed400,
                size: 36,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              AppStrings.s("delete_account"),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: _kDark,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              AppStrings.s("this_will_permanently_delete_your_account_"),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: kGrey500,
                height: 1.6,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: kGrey200, width: 1.5),
                      ),
                      foregroundColor: kGrey600,
                    ),
                    child: Text(
                      AppStrings.s("cancel"),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kRed400,
                      foregroundColor: kWhite,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      AppStrings.s("delete"),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Generic Loading Dialog ───────────────────────────────────────────────────

class _LoadingDialog extends StatelessWidget {
  final String message;
  final String subtitle;

  const _LoadingDialog({required this.message, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: kTransparent,
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: kWhite,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: _kPrimary),
            const SizedBox(height: 20),
            Text(
              message,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _kDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(subtitle, style: const TextStyle(fontSize: 12, color: kGrey)),
          ],
        ),
      ),
    );
  }
}

// ─── AppBar Background ────────────────────────────────────────────────────────

class _SettingsAppBarBg extends StatelessWidget {
  final AnimationController ctrl;
  const _SettingsAppBarBg({required this.ctrl});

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
          Positioned(
            right: -40,
            top: -40,
            child: _Blob(size: 200, opacity: 0.08),
          ),
          Positioned(
            left: 20,
            bottom: -30,
            child: _Blob(size: 110, opacity: 0.06),
          ),
          Positioned(
            right: 80,
            bottom: 14,
            child: _Blob(size: 55, opacity: 0.10),
          ),
          Positioned.fill(
            child: SafeArea(
              child: AnimatedBuilder(
                animation: ctrl,
                builder: (_, child) => Opacity(
                  opacity: ctrl.value,
                  child: Transform.translate(
                    offset: Offset(0, 20 * (1 - ctrl.value)),
                    child: child,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: kWhite.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.tune_rounded,
                        color: kWhite,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppStrings.s("settings"),
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: kWhite,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppStrings.s("customize_your_experience"),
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
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Shared Helpers ───────────────────────────────────────────────────────────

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
            offset: Offset(0, 24 * (1 - curve)),
            child: c,
          ),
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
