// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  App-wide design tokens
//  Import this file everywhere instead of re-declaring private constants.
// ═══════════════════════════════════════════════════════════════════════════════


// ── Centralized color values (migrated from feature files) ───────────────────
const kColor0C6C63FF = Color(0X0C6C63FF);
const kColor1A000000 = Color(0X1A000000);
const kColor33000000 = Color(0X33000000);
const kColor40000000 = Color(0X40000000);
const kColorFF009CDE = Color(0XFF009CDE);
const kColorFF00C853 = Color(0XFF00C853);
const kColorFF0E1828 = Color(0XFF0E1828);
const kColorFF0F0D1C = Color(0XFF0F0D1C);
const kColorFF10B981 = Color(0XFF10B981);
const kColorFF12101E = Color(0XFF12101E);
const kColorFF12101F = Color(0XFF12101F);
const kColorFF1A1530 = Color(0XFF1A1530);
const kColorFF1A1A2E = Color(0XFF1A1A2E);
const kColorFF1A1D2E = Color(0XFF1A1D2E);
const kColorFF1B2838 = Color(0XFF1B2838);
const kColorFF1C1A2E = Color(0XFF1C1A2E);
const kColorFF1C1C1E = Color(0XFF1C1C1E);
const kColorFF1C1D38 = Color(0XFF1C1D38);
const kColorFF1E9460 = Color(0XFF1E9460);
const kColorFF2196F3 = Color(0XFF2196F3);
const kColorFF25A244 = Color(0XFF25A244);
const kColorFF25D366 = Color(0XFF25D366);
const kColorFF27A89E = Color(0XFF27A89E);
const kColorFF27AE74 = Color(0XFF27AE74);
const kColorFF2C2843 = Color(0XFF2C2843);
const kColorFF2D7A4F = Color(0XFF2D7A4F);
const kColorFF3ECFC6 = Color(0XFF3ECFC6);
const kColorFF4285F4 = Color(0XFF4285F4);
const kColorFF43A047 = Color(0XFF43A047);
const kColorFF45B7D1 = Color(0XFF45B7D1);
const kColorFF5468FF = Color(0XFF5468FF);
const kColorFF5A8EFF = Color(0XFF5A8EFF);
const kColorFF5B4FE9 = Color(0XFF5B4FE9);
const kColorFF5B6AF0 = Color(0XFF5B6AF0);
const kColorFF7C6FFF = Color(0XFF7C6FFF);
const kColorFF8886A0 = Color(0XFF8886A0);
const kColorFF8A8FAB = Color(0XFF8A8FAB);
const kColorFF8A94A6 = Color(0XFF8A94A6);
const kColorFF8B84FF = Color(0XFF8B84FF);
const kColorFF8B85FF = Color(0XFF8B85FF);
const kColorFF8B87A8 = Color(0XFF8B87A8);
const kColorFF8E8BAA = Color(0XFF8E8BAA);
const kColorFF9896B0 = Color(0XFF9896B0);
const kColorFF9B9BB0 = Color(0XFF9B9BB0);
const kColorFF9C8FFF = Color(0XFF9C8FFF);
const kColorFFBBB9D0 = Color(0XFFBBB9D0);
const kColorFFD94F4F = Color(0XFFD94F4F);
const kColorFFE05050 = Color(0XFFE05050);
const kColorFFE05252 = Color(0XFFE05252);
const kColorFFE3F2FD = Color(0XFFE3F2FD);
const kColorFFE4E6F0 = Color(0XFFE4E6F0);
const kColorFFE53935 = Color(0XFFE53935);
const kColorFFE6E4F8 = Color(0XFFE6E4F8);
const kColorFFE8C070 = Color(0XFFE8C070);
const kColorFFEAE8F8 = Color(0XFFEAE8F8);
const kColorFFECEBFF = Color(0XFFECEBFF);
const kColorFFECFDF5 = Color(0XFFECFDF5);
const kColorFFEEECFD = Color(0XFFEEECFD);
const kColorFFEEF0F6 = Color(0XFFEEF0F6);
const kColorFFEF4444 = Color(0XFFEF4444);
const kColorFFF0EFFE = Color(0XFFF0EFFE);
const kColorFFF4F3FF = Color(0XFFF4F3FF);
const kColorFFF4F5FB = Color(0XFFF4F5FB);
const kColorFFF59E0B = Color(0XFFF59E0B);
const kColorFFF6F5FF = Color(0XFFF6F5FF);
const kColorFFF7F6FF = Color(0XFFF7F6FF);
const kColorFFF7F8FC = Color(0XFFF7F8FC);
const kColorFFFEF2F2 = Color(0XFFFEF2F2);
const kColorFFFF385C = Color(0XFFFF385C);
const kColorFFFF4757 = Color(0XFFFF4757);
const kColorFFFF5252 = Color(0XFFFF5252);
const kColorFFFF5722 = Color(0XFFFF5722);
const kColorFFFF6B6B = Color(0XFFFF6B6B);
const kColorFFFF6B9D = Color(0XFFFF6B9D);
const kColorFFFF8E6B = Color(0XFFFF8E6B);
const kColorFFFFB347 = Color(0XFFFFB347);
const kColorFFFFC107 = Color(0XFFFFC107);
const kColorFFFFD700 = Color(0XFFFFD700);
const kColorFFFFF8E1 = Color(0XFFFFF8E1);

// ── Brand Colors ──────────────────────────────────────────────────────────────
const kPrimary      = Color(0xFF6C63FF); // purple
const kPrimaryDark  = Color(0xFF4B44CC); // darker purple (pressed state)
const kPrimaryGlow  = Color(0x336C63FF); // purple with opacity (glow/shadow)
const kTeal         = Color(0xFF4ECDC4);
const kTealDark     = Color(0xFF35A89F); // darker teal
const kTealGlow     = Color(0x334ECDC4); // teal with opacity
const kGold         = Color(0xFFD4A853);

// ── Backgrounds ───────────────────────────────────────────────────────────────
const kBg           = Color(0xFFF8F9FD); // main background
const kSurface      = Color(0xFFFFFFFF); // card / sheet background
const kSurfaceDark  = Color(0xFFEFEDF8); // slightly darker surface

// ── Ink / Text ────────────────────────────────────────────────────────────────
const kInk          = Color(0xFF1A1830); // primary text
const kInkLight     = Color(0xFF6B6880); // secondary text
const kLight        = Color(0xFFAAABBD); // hint / disabled text

// ── Borders & Dividers ────────────────────────────────────────────────────────
const kDivider      = Color(0xFFEAE8F5);
const kBorder       = Color(0xFFDDDBF0); // input / card border

// ── Status Colors ─────────────────────────────────────────────────────────────
const kSuccess      = Color(0xFF4CAF50);
const kSuccessBg    = Color(0xFFE8F5E9);
const kWarning      = Color(0xFFFFB74D);
const kWarningBg    = Color(0xFFFFF3E0);
const kError        = Color(0xFFEF5350);
const kErrorBg      = Color(0xFFFFEBEE);
const kInfo         = Color(0xFF29B6F6);
const kInfoBg       = Color(0xFFE1F5FE);

// ── Base material colors used across widgets ──────────────────────────────────
const kWhite       = Color(0xFFFFFFFF);
const kBlack       = Color(0xFF000000);
const kBlack12     = Color(0x1F000000);
const kBlack45     = Color(0x73000000);
const kBlack54     = Color(0x8A000000);
const kBlack87     = Color(0xDD000000);
const kWhite38     = Color(0x61FFFFFF);
const kWhite70     = Color(0xB3FFFFFF);
const kGrey        = Color(0xFF9E9E9E);
const kGrey50      = Color(0xFFFAFAFA);
const kGrey100     = Color(0xFFF5F5F5);
const kGrey200     = Color(0xFFEEEEEE);
const kGrey300     = Color(0xFFE0E0E0);
const kGrey400     = Color(0xFFBDBDBD);
const kGrey500     = Color(0xFF9E9E9E);
const kGrey600     = Color(0xFF757575);
const kGrey700     = Color(0xFF616161);
const kRed         = Color(0xFFF44336);
const kRed50       = Color(0xFFFFEBEE);
const kRed100      = Color(0xFFFFCDD2);
const kRed300      = Color(0xFFE57373);
const kRed400      = Color(0xFFEF5350);
const kRed500      = Color(0xFFF44336);
const kRed600      = Color(0xFFE53935);
const kPink        = Color(0xFFE91E63);
const kTransparent = Color(0x00000000);

// ── Category Colors ───────────────────────────────────────────────────────────
const kHouse        = Color(0xFF6C63FF); // purple  → houses
const kCar          = Color(0xFF4ECDC4); // teal    → cars
const kGarage       = Color(0xFFD4A853); // gold    → garages

// ── Overlays ──────────────────────────────────────────────────────────────────
const kOverlayLight = Color(0x0F000000); // subtle dark overlay on cards
const kOverlayDark  = Color(0x66000000); // bottom-sheet / modal scrim

// ── Gradients ─────────────────────────────────────────────────────────────────

/// Three-stop purple — HomeHeader background.
const LinearGradient kHeaderGradient = LinearGradient(
  begin:  Alignment.topLeft,
  end:    Alignment.bottomRight,
  colors: [Color(0xFF8B84FF), kPrimary, Color(0xFF5A8EFF)],
  stops:  [0.0, 0.55, 1.0],
);

/// Two-stop purple → teal — buttons, badges, FAB.
const LinearGradient kAccentGradient = LinearGradient(
  colors: [kPrimary, kTeal],
  begin:  Alignment.topLeft,
  end:    Alignment.bottomRight,
);

/// Subtle surface gradient — card backgrounds.
const LinearGradient kCardGradient = LinearGradient(
  colors: [kSurface, kSurfaceDark],
  begin:  Alignment.topLeft,
  end:    Alignment.bottomRight,
);

/// Gold gradient — premium / featured listings badge.
const LinearGradient kGoldGradient = LinearGradient(
  colors: [Color(0xFFE8C06A), kGold],
  begin:  Alignment.topLeft,
  end:    Alignment.bottomRight,
);
