import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'App Strings.dart';

class TranslationService {
  TranslationService._();

  // Cache v2 discards entries from the old cache, which stored failed network
  // requests as English text and could make them look like successful
  // translations forever.
  static const String _cachePrefix = 'trans_cache_v2_';
  static int _requestGeneration = 0;

  // ── Public entry point ────────────────────────────────────────────────────
  static Future<void> initialize([String? requestedLanguage]) async {
    final generation = ++_requestGeneration;
    final prefs = await SharedPreferences.getInstance();
    final langCode =
        requestedLanguage ?? prefs.getString('language_code') ?? 'en';
    await _activateLanguage(langCode, prefs, generation);
  }

  // ── Retranslate when user changes language ────────────────────────────────
  static Future<void> retranslate(String newLangCode) async {
    final generation = ++_requestGeneration;
    final prefs = await SharedPreferences.getInstance();
    await _activateLanguage(newLangCode, prefs, generation);
  }

  /// Returns cached translations for startup's synchronous first-frame path.
  static Map<String, String> cachedTranslations(
    SharedPreferences prefs,
    String languageCode,
  ) => _loadCacheFromPrefs(prefs, languageCode);

  static Future<void> _activateLanguage(
    String langCode,
    SharedPreferences prefs,
    int generation,
  ) async {
    if (langCode == 'en') {
      if (generation == _requestGeneration) AppStrings.setTranslations({});
      return;
    }

    // Each language owns its cache. Reusing it avoids re-translating on every
    // switch and avoids rate-limit fallbacks that made results inconsistent.
    final translations = _loadCacheFromPrefs(prefs, langCode);
    if (generation == _requestGeneration && translations.isNotEmpty) {
      AppStrings.setTranslations(translations);
      print(
        '[Translation] Loaded ${translations.length} cached strings ($langCode)',
      );
    }

    final missing = <String, String>{
      for (final entry in AppStrings.defaults.entries)
        if (!translations.containsKey(entry.key)) entry.key: entry.value,
    };
    if (missing.isEmpty) return;

    print('[Translation] Fetching ${missing.length} strings for $langCode…');
    final newlyTranslated = await _translateAll(
      strings: missing,
      target: langCode,
    );
    translations.addAll(newlyTranslated);

    // Persist only successful translations. Failed entries stay absent so a
    // later startup or language switch can retry instead of caching English.
    if (newlyTranslated.isNotEmpty) {
      await _saveCacheToPrefs(prefs, langCode, translations);
    }

    if (generation == _requestGeneration) {
      AppStrings.setTranslations(translations);
      if (newlyTranslated.isEmpty) {
        print('[Translation] Translation unavailable; using English fallback.');
      } else {
        print(
          '[Translation] Added ${newlyTranslated.length} translations ($langCode).',
        );
      }
    }
  }

  // ── Translate all strings in parallel batches of 10 ──────────────────────
  static Future<Map<String, String>> _translateAll({
    required Map<String, String> strings,
    required String target,
  }) async {
    final keys = strings.keys.toList();
    final values = strings.values.toList();
    final results = <String, String>{};

    const batchSize = 10;
    for (int i = 0; i < keys.length; i += batchSize) {
      final end = (i + batchSize).clamp(0, keys.length);
      final batchKeys = keys.sublist(i, end);
      final batchValues = values.sublist(i, end);

      // Translate all strings in this batch at the same time
      final translated = await Future.wait(
        List.generate(
          batchKeys.length,
          (j) => _translateText(text: batchValues[j], target: target),
        ),
      );

      for (int j = 0; j < batchKeys.length; j++) {
        final value = translated[j];
        if (value != null) results[batchKeys[j]] = value;
      }

      // Small pause between batches so Google doesn't rate-limit us
      if (end < keys.length) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
    }

    return results;
  }

  // ── Single string translation via Google Translate (no API key needed) ────
  static Future<String?> _translateText({
    required String text,
    required String target,
    String source = 'en',
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return text;
    final leadingWhitespace = text.substring(0, text.indexOf(trimmed));
    final trailingWhitespace = text.substring(
      text.lastIndexOf(trimmed) + trimmed.length,
    );

    // Keep format tokens out of the machine translation. Even numeric tokens
    // can be changed or dropped by some languages' translation models.
    final placeholders = <String, String>{};
    var translatableText = trimmed.replaceAllMapped(RegExp(r'\{\d+\}'), (
      match,
    ) {
      final token = 'ZXQPH${placeholders.length}QXZ';
      placeholders[token] = match[0]!;
      return token;
    });

    try {
      final uri = Uri.parse(
        'https://translate.googleapis.com/translate_a/single'
        '?client=gtx'
        '&sl=$source'
        '&tl=$target'
        '&dt=t'
        '&q=${Uri.encodeComponent(translatableText)}',
      );

      final res = await http
          .get(uri, headers: {'User-Agent': 'Mozilla/5.0'})
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        // Response format: [[[translatedChunk, original], ...], ...]
        final buffer = StringBuffer();
        for (final chunk in (data[0] as List)) {
          if (chunk[0] != null) buffer.write(chunk[0]);
        }
        var result = buffer.toString();
        if (result.isNotEmpty) {
          for (final entry in placeholders.entries) {
            result = result.replaceAll(entry.key, entry.value);
          }
          return '$leadingWhitespace$result$trailingWhitespace';
        }
      }
    } catch (e) {
      print('[Translation] Failed for "$text": $e');
    }
    return null;
  }

  // ── Cache helpers ─────────────────────────────────────────────────────────
  static Future<void> _saveCacheToPrefs(
    SharedPreferences prefs,
    String lang,
    Map<String, String> data,
  ) {
    return prefs.setString('$_cachePrefix$lang', jsonEncode(data));
  }

  static Map<String, String> _loadCacheFromPrefs(
    SharedPreferences prefs,
    String lang,
  ) {
    final raw = prefs.getString('$_cachePrefix$lang');
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v as String));
    } catch (_) {
      return {};
    }
  }

  // ── On-demand translation for dynamic content (property names etc.) ───────
  static Future<String> translateOnDemand(
    String text,
    String targetLang,
  ) async {
    if (targetLang == 'en') return text;
    final result = await _translateText(text: text, target: targetLang);
    return result ?? text;
  }
}
