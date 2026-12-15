import 'package:final_rental_app2/app_Token.dart';
// ─── language_detection_dialog.dart ──────────────────────────────────────────
// Shows ONCE on first app open.
// Detects user's country from IP (no GPS needed, no permission needed).
// Asks if they want to switch to their country's language.
// Never shows again after the user answers.

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'Translation Provider.dart';

import 'package:provider/provider.dart';

import 'App Strings.dart';

const Color _kPurple = kColorFF7C6FFF;
const Color _kTeal = kColorFF3ECFC6;

class LanguageDetectionService {
  static const String _askedKey = 'language_dialog_answered';

  // ── Detect country from IP (free, no key, no permission) ──────────────────
  // Tries 3 free IP geolocation APIs in order
  static Future<Map<String, String>?> detectCountryFromIp() async {
    final mirrors = [
      'https://ipapi.co/json/',
      'https://ip-api.com/json/?fields=country,countryCode',
      'https://ipwho.is/',
    ];

    for (final url in mirrors) {
      try {
        final res = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          // Each API uses slightly different field names
          final countryName =
              (data['country_name'] ?? data['country'] ?? '') as String;
          final countryCode =
              (data['country_code'] ?? data['countryCode'] ?? '') as String;
          if (countryName.isNotEmpty && countryCode.isNotEmpty) {
            return {'name': countryName, 'code': countryCode};
          }
        }
      } catch (_) {
        continue; // try next mirror
      }
    }
    return null; // all failed
  }

  // ── Main entry point — call from SplashScreen or first screen ────────────
  // Shows the dialog only if:
  //   1. User hasn't answered before
  //   2. Detected language is different from current (English)
  static Future<void> checkAndShowDialog(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();

    // Already answered before → skip
    if (prefs.getBool(_askedKey) == true) return;

    // Detect country
    final country = await detectCountryFromIp();
    if (country == null) return; // detection failed → skip silently

    final countryName = country['name']!;
    final langCode = LocationLanguageMapper.getLanguageCode(countryName);
    final langName = LocationLanguageMapper.getLanguageName(countryName);
    final isRtl = LocationLanguageMapper.isRtl(langCode);

    // Already English → no need to ask
    if (langCode == 'en') {
      await prefs.setBool(_askedKey, true);
      return;
    }

    // Show dialog
    if (context.mounted) {
      await showDialog(
        context: context,
        barrierDismissible: false, // force user to choose
        builder: (_) => _LanguageDialog(
          countryName: countryName,
          langCode: langCode,
          langName: langName,
          isRtl: isRtl,
          onAnswered: (accepted) async {
            await prefs.setBool(_askedKey, true);
            if (accepted && context.mounted) {
              await context.read<TranslationProvider>().changeLanguage(
                langCode,
                langName,
                isRtl,
              );
            }
          },
        ),
      );
    }
  }

  // ── Reset (for testing or if user wants to re-trigger) ───────────────────
  static Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_askedKey);
  }
}

// ─── location_language_mapper.dart ───────────────────────────────────────────
// Drop this file into your project alongside location_setup_screen.dart.
// It maps a country name (from GeoNames) → BCP-47 language code.
// Default is 'en' (English) for any unknown country.

class LocationLanguageMapper {
  LocationLanguageMapper._();

  /// Returns a BCP-47 language code for the given [countryName].
  /// Falls back to 'en' if the country is not in the map.
  static String getLanguageCode(String countryName) {
    return _countryToLanguage[countryName] ?? 'en';
  }

  /// Returns a human-readable language name for display (e.g. "Arabic").
  static String getLanguageName(String countryName) {
    final code = getLanguageCode(countryName);
    return _languageNames[code] ?? 'English';
  }

  /// Whether the language is RTL (right-to-left).
  static bool isRtl(String languageCode) => const {
    'ar',
    'fa',
    'he',
    'ur',
    'ps',
    'ug',
    'sd',
    'yi',
  }.contains(languageCode);

  // ── Country → Language code map ──────────────────────────────────────────
  // Covers the most common countries. All others default to 'en'.
  static const Map<String, String> _countryToLanguage = {
    // Arabic-speaking world
    'Algeria': 'ar',
    'Bahrain': 'ar',
    'Comoros': 'ar',
    'Djibouti': 'ar',
    'Egypt': 'ar',
    'Iraq': 'ar',
    'Jordan': 'ar',
    'Kuwait': 'ar',
    'Lebanon': 'ar',
    'Libya': 'ar',
    'Mauritania': 'ar',
    'Morocco': 'ar',
    'Oman': 'ar',
    'Palestine': 'ar',
    'Qatar': 'ar',
    'Saudi Arabia': 'ar',
    'Somalia': 'ar',
    'Sudan': 'ar',
    'Syria': 'ar',
    'Tunisia': 'ar',
    'United Arab Emirates': 'ar',
    'Yemen': 'ar',

    // French-speaking world
    'France': 'fr',
    'Belgium': 'fr',
    'Switzerland': 'fr',
    'Canada': 'fr', // override per region if needed
    'Luxembourg': 'fr',
    'Monaco': 'fr',
    'Senegal': 'fr',
    'Ivory Coast': 'fr',
    "Côte d'Ivoire": 'fr',
    'Mali': 'fr',
    'Burkina Faso': 'fr',
    'Niger': 'fr',
    'Chad': 'fr',
    'Cameroon': 'fr',
    'Congo': 'fr',
    'Democratic Republic of the Congo': 'fr',
    'Gabon': 'fr',
    'Guinea': 'fr',
    'Madagascar': 'fr',
    'Rwanda': 'fr',
    'Haiti': 'fr',
    'Benin': 'fr',
    'Togo': 'fr',
    'Burundi': 'fr',
    'Central African Republic': 'fr',

    // Spanish-speaking world
    'Spain': 'es',
    'Mexico': 'es',
    'Argentina': 'es',
    'Colombia': 'es',
    'Chile': 'es',
    'Peru': 'es',
    'Venezuela': 'es',
    'Ecuador': 'es',
    'Bolivia': 'es',
    'Paraguay': 'es',
    'Uruguay': 'es',
    'Cuba': 'es',
    'Dominican Republic': 'es',
    'Guatemala': 'es',
    'Honduras': 'es',
    'El Salvador': 'es',
    'Nicaragua': 'es',
    'Costa Rica': 'es',
    'Panama': 'es',
    'Equatorial Guinea': 'es',

    // Portuguese
    'Brazil': 'pt',
    'Portugal': 'pt',
    'Angola': 'pt',
    'Mozambique': 'pt',
    'Cape Verde': 'pt',
    'Guinea-Bissau': 'pt',
    'São Tomé and Príncipe': 'pt',
    'East Timor': 'pt',

    // German
    'Germany': 'de',
    'Austria': 'de',
    'Liechtenstein': 'de',

    // Russian / post-Soviet
    'Russia': 'ru',
    'Belarus': 'ru',
    'Kazakhstan': 'ru',
    'Kyrgyzstan': 'ru',
    'Tajikistan': 'ru',

    // Turkish
    'Turkey': 'tr',
    'Türkiye': 'tr',
    'Northern Cyprus': 'tr',

    // Persian / Farsi
    'Iran': 'fa',
    'Afghanistan': 'fa', // Dari = fa variant
    // Urdu / Hindi
    'Pakistan': 'ur',
    'India': 'hi',

    // Chinese
    'China': 'zh',
    'Taiwan': 'zh',
    'Hong Kong': 'zh',
    'Macau': 'zh',
    'Singapore': 'zh',

    // Japanese
    'Japan': 'ja',

    // Korean
    'South Korea': 'ko',
    'North Korea': 'ko',

    // Indonesian / Malay
    'Indonesia': 'id',
    'Malaysia': 'ms',
    'Brunei': 'ms',

    // Italian
    'Italy': 'it',
    'San Marino': 'it',
    'Vatican City': 'it',

    // Dutch
    'Netherlands': 'nl',
    'Suriname': 'nl',

    // Polish
    'Poland': 'pl',

    // Ukrainian
    'Ukraine': 'uk',

    // Romanian
    'Romania': 'ro',
    'Moldova': 'ro',

    // Hungarian
    'Hungary': 'hu',

    // Czech
    'Czech Republic': 'cs',
    'Czechia': 'cs',

    // Swedish
    'Sweden': 'sv',

    // Norwegian
    'Norway': 'no',

    // Danish
    'Denmark': 'da',

    // Finnish
    'Finland': 'fi',

    // Greek
    'Greece': 'el',
    'Cyprus': 'el',

    // Hebrew
    'Israel': 'he',

    // Thai
    'Thailand': 'th',

    // Vietnamese
    'Vietnam': 'vi',

    // Bengali
    'Bangladesh': 'bn',

    // Amharic
    'Ethiopia': 'am',

    // Swahili
    'Tanzania': 'sw',
    'Kenya': 'sw',
    'Uganda': 'sw',

    // Filipino
    'Philippines': 'fil',

    // English-primary (explicit for clarity)
    'United States': 'en',
    'United Kingdom': 'en',
    'Australia': 'en',
    'New Zealand': 'en',
    'Ireland': 'en',
    'South Africa': 'en',
    'Nigeria': 'en',
    'Ghana': 'en',
    'Zimbabwe': 'en',
    'Jamaica': 'en',
    'Trinidad and Tobago': 'en',
    'Papua New Guinea': 'en',
  };

  // ── Language code → display name ──────────────────────────────────────────
  static const Map<String, String> _languageNames = {
    'en': 'English',
    'ar': 'Arabic',
    'fr': 'French',
    'es': 'Spanish',
    'pt': 'Portuguese',
    'de': 'German',
    'ru': 'Russian',
    'tr': 'Turkish',
    'fa': 'Persian',
    'ur': 'Urdu',
    'hi': 'Hindi',
    'zh': 'Chinese',
    'ja': 'Japanese',
    'ko': 'Korean',
    'id': 'Indonesian',
    'ms': 'Malay',
    'it': 'Italian',
    'nl': 'Dutch',
    'pl': 'Polish',
    'uk': 'Ukrainian',
    'ro': 'Romanian',
    'hu': 'Hungarian',
    'cs': 'Czech',
    'sv': 'Swedish',
    'no': 'Norwegian',
    'da': 'Danish',
    'fi': 'Finnish',
    'el': 'Greek',
    'he': 'Hebrew',
    'th': 'Thai',
    'vi': 'Vietnamese',
    'bn': 'Bengali',
    'am': 'Amharic',
    'sw': 'Swahili',
    'fil': 'Filipino',
  };
}

// ─── The Dialog Widget ────────────────────────────────────────────────────────
class _LanguageDialog extends StatefulWidget {
  final String countryName;
  final String langCode;
  final String langName;
  final bool isRtl;
  final Function(bool accepted) onAnswered;

  const _LanguageDialog({
    required this.countryName,
    required this.langCode,
    required this.langName,
    required this.isRtl,
    required this.onAnswered,
  });

  @override
  State<_LanguageDialog> createState() => _LanguageDialogState();
}

class _LanguageDialogState extends State<_LanguageDialog>
    with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  late AnimationController _anim;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _scale = CurvedAnimation(parent: _anim, curve: Curves.elasticOut);
    _anim.forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  // Flag emoji from country code (works on all platforms)
  String _flagEmoji(String code) {
    if (code.length != 2) return '🌍';
    return String.fromCharCodes(
      code.toUpperCase().codeUnits.map((c) => c + 127397),
    );
  }

  Future<void> _handleChoice(bool accepted) async {
    setState(() => _isLoading = true);
    await widget.onAnswered(accepted);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        elevation: 0,
        backgroundColor: kTransparent,
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: kWhite,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: _kPurple.withOpacity(0.15),
                blurRadius: 40,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: _isLoading ? _buildLoading() : _buildContent(),
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return SizedBox(
      height: 160,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [_kPurple, _kTeal]),
                shape: BoxShape.circle,
              ),
              child: const Padding(
                padding: EdgeInsets.all(14),
                child: CircularProgressIndicator(strokeWidth: 3, color: kWhite),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Setting up ${widget.langName}…',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: kColorFF12101E,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Flag + globe icon ──────────────────────────────────────────────
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_kPurple, _kTeal],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: _kPurple.withOpacity(0.3),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Center(
            child: Text(
              _flagEmoji(
                widget.langCode == 'ar'
                    ? 'SA'
                    : widget.langCode == 'fr'
                    ? 'FR'
                    : widget.langCode == 'es'
                    ? 'ES'
                    : widget.langCode == 'pt'
                    ? 'PT'
                    : widget.langCode == 'de'
                    ? 'DE'
                    : widget.langCode == 'tr'
                    ? 'TR'
                    : widget.langCode == 'ru'
                    ? 'RU'
                    : widget.langCode == 'zh'
                    ? 'CN'
                    : widget.langCode == 'ja'
                    ? 'JP'
                    : widget.langCode == 'ko'
                    ? 'KR'
                    : 'UN',
              ),
              style: const TextStyle(fontSize: 38),
            ),
          ),
        ),

        const SizedBox(height: 20),

        // ── Title ──────────────────────────────────────────────────────────
        ShaderMask(
          shaderCallback: (b) =>
              const LinearGradient(colors: [_kPurple, _kTeal]).createShader(b),
          child: Text(
            AppStrings.s("language_detected"),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: kWhite,
              letterSpacing: -0.5,
            ),
          ),
        ),

        const SizedBox(height: 10),

        // ── Message ────────────────────────────────────────────────────────
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: const TextStyle(
              fontSize: 14,
              color: kColorFF8886A0,
              height: 1.5,
            ),
            children: [
              TextSpan(text: AppStrings.s("you_appear_to_be_in")),
              TextSpan(
                text: widget.countryName,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: kColorFF12101E,
                ),
              ),
              TextSpan(
                text: AppStrings.s("nwould_you_like_to_switch_the_app_to"),
              ),
              TextSpan(
                text: widget.langName,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _kPurple,
                ),
              ),
              TextSpan(text: AppStrings.s("text_5bab61e")),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // ── Buttons ────────────────────────────────────────────────────────
        Row(
          children: [
            // Keep English
            Expanded(
              child: GestureDetector(
                onTap: () => _handleChoice(false),
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    color: kColorFFF4F3FF,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: kColorFF7C6FFF.withOpacity(0.2)),
                  ),
                  child: Center(
                    child: Text(
                      AppStrings.s("keep_english"),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: kColorFF8886A0,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 12),

            // Switch language
            Expanded(
              child: GestureDetector(
                onTap: () => _handleChoice(true),
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_kPurple, _kTeal],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: _kPurple.withOpacity(0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      'Use ${widget.langName}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: kWhite,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // ── Fine print ─────────────────────────────────────────────────────
        Text(
          AppStrings.s("you_can_always_change_this_in_settings"),
          style: TextStyle(fontSize: 11, color: kGrey400),
        ),
      ],
    );
  }
}
