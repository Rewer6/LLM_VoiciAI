import 'package:flutter/material.dart';

class Pallete {
  static const Color backgroundColor   = Color(0xFF0E0E12);
  static const Color surfaceColor      = Color(0xFF1A1A24);
  static const Color surfaceElevated   = Color(0xFF23233A);

  static const Color primaryColor      = Color(0xFF7C6FF7);
  static const Color primaryLight      = Color(0xFFA78BFA);

  static const Color mainFontColor     = Color(0xFFEAEAF0);
  static const Color secondaryText     = Color(0xFF8A8AA0);

  static const Color borderColor       = Color(0xFF303048);
  static const Color menuColor         = Color(0xFFEAEAF0);
  static const Color blackColor        = Color(0xFF13121A);
  static const Color greyColor         = Color(0xFF55556A);

  // Legacy aliases used by other screens
  static const Color assistantCircleColor     = primaryColor;
  static const Color firstSuggestionBoxColor  = surfaceColor;
  static const Color secondSuggestionBoxColor = surfaceColor;
  static const Color thirdSuggestionBoxColor  = surfaceColor;
  static const Color whiteColor               = Colors.white;
  static const Color lightBackgroundColor     = Colors.white;

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF4A42E8), Color(0xFF7C6FF7)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
