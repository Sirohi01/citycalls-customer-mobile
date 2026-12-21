import 'package:material_ui/material_ui.dart';

import '../../storefront/store_theme.dart';

/// Colours for the booking steps, taken from the service's brand so the
/// flow looks like the page it came from: amber for ClapPro, gold for
/// HiGlow, black with lime for everything else (like the home header).
/// Set once when a booking starts (service page → first step); the flow is
/// strictly linear, so one shared value is enough.
abstract final class BookingTint {
  static StoreTheme _theme = StoreThemes.classic;
  static bool _brand = false;

  static void use(StoreTheme theme, {required bool brand}) {
    _theme = theme;
    _brand = brand;
  }

  static const _ink = Color(0xFF111111);
  static const _lime = Color(0xFF8BD450);

  /// Icons, selected borders, progress and main buttons; always readable on
  /// white and with white text on it.
  static Color get accent {
    if (!_brand) return _ink;
    final a = _theme.accent;
    final hsl = HSLColor.fromColor(a);
    return hsl.withLightness(hsl.lightness.clamp(0.0, 0.32)).toColor();
  }

  /// Soft fill behind icons and selected cards.
  static Color get soft => Color.alphaBlend(
        (_brand ? _theme.accent : _lime).withValues(alpha: 0.16),
        Colors.white,
      );

  /// Very pale wash for page gradients and info boxes.
  static Color get wash => Color.alphaBlend(
        (_brand ? _theme.accent : _lime).withValues(alpha: 0.07),
        Colors.white,
      );

  /// "#RRGGBB" for the Razorpay sheet.
  static String get hex =>
      '#${(accent.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}
