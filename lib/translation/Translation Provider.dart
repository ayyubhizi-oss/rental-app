import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'App Strings.dart';
import 'Translation Service.dart';

class TranslationProvider extends ChangeNotifier {
  String _langCode = 'en';
  String _langName = 'English';
  bool _isRtl = false;
  bool _isLoading = false;
  int _languageChangeGeneration = 0;

  String get langCode => _langCode;
  String get langName => _langName;
  bool get isRtl => _isRtl;
  bool get isLoading => _isLoading;

  TextDirection get textDirection =>
      _isRtl ? TextDirection.rtl : TextDirection.ltr;

  // ── Called once at startup from main() ───────────────────────────────────
  Future<void> loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _langCode = prefs.getString('language_code') ?? 'en';
    _langName = prefs.getString('language_name') ?? 'English';
    _isRtl = prefs.getBool('is_rtl') ?? false;

    // Load cached translations into AppStrings immediately.
    if (_langCode != 'en') {
      AppStrings.setTranslations(
        TranslationService.cachedTranslations(prefs, _langCode),
      );
    }

    notifyListeners();
  }

  /// Fetch missing machine translations after the first frame. Cached text is
  /// already loaded by [loadFromPrefs], so offline startup stays responsive.
  Future<void> initializeTranslations() async {
    await TranslationService.initialize(_langCode);
    notifyListeners();
  }

  // ── Called when user accepts a new language ───────────────────────────────
  Future<void> changeLanguage(
    String newLangCode,
    String newLangName,
    bool rtl,
  ) async {
    if (newLangCode == _langCode && !_isLoading) return;

    final generation = ++_languageChangeGeneration;
    _isLoading = true;
    notifyListeners();

    try {
      await TranslationService.retranslate(newLangCode);
      if (generation != _languageChangeGeneration) return;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('language_code', newLangCode);
      await prefs.setString('language_name', newLangName);
      await prefs.setBool('is_rtl', rtl);

      if (generation != _languageChangeGeneration) return;
      _langCode = newLangCode;
      _langName = newLangName;
      _isRtl = rtl;
    } finally {
      if (generation == _languageChangeGeneration) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }
}
