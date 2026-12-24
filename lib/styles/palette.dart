import 'package:flutter/material.dart';

import '../l10n/catalog.dart';

/// Installation-level visual preferences only. Stable enum names are stored
/// independently of the display brightness and never sent with a profile.
enum AppPalette {
  violet('بنفسجي غريب', Color(0xff5946e3), Color(0xffb4adff)),
  berry('توت دافئ', Color(0xff9d2b58), Color(0xffffadcd)),
  teal('فيروزي عميق', Color(0xff00695e), Color(0xff78decb));

  const AppPalette(this._label, this._light, this._dark);
  final String _label;
  String get label => tr(_label);
  final Color _light, _dark;

  Color accent(bool dark) => dark ? _dark : _light;

  Color backdrop(bool dark) => switch (this) {
    violet => dark ? const Color(0xff10111b) : const Color(0xfff5f6fa),
    berry => dark ? const Color(0xff191116) : const Color(0xfffbf5f7),
    teal => dark ? const Color(0xff091817) : const Color(0xfff1f7f6),
  };

  ColorScheme scheme(bool dark) {
    final base = ColorScheme.fromSeed(
      seedColor: _light,
      brightness: dark ? Brightness.dark : Brightness.light,
    );
    if (this != violet) {
      // Retain the paired Material foregrounds for generated container tones.
      // Keep a clear contrast between cards, input fields and the background.
      return base.copyWith(
        primary: accent(dark),
        onPrimary: dark ? base.onPrimary : Colors.white,
        // The generated light tone is a neon behind whole tiles and messages.
        primaryContainer: dark
            ? base.primaryContainer
            : Color.alphaBlend(_light.withValues(alpha: .13), Colors.white),
        onPrimaryContainer: dark ? base.onPrimaryContainer : _light,
        surface: dark ? base.surfaceContainer : Colors.white,
        surfaceContainerLow: dark
            ? base.surfaceContainerHigh
            : base.surfaceContainerLow,
        outlineVariant: Color.alphaBlend(
          base.onSurface.withValues(alpha: dark ? .14 : .11),
          dark ? base.surfaceContainer : Colors.white,
        ),
      );
    }
    // Keep the original Ghareeb palette unchanged for existing installations.
    return base.copyWith(
      primary: accent(dark),
      onPrimary: dark ? const Color(0xff251250) : Colors.white,
      surface: dark ? const Color(0xff191b28) : Colors.white,
      onSurface: dark ? const Color(0xfff6f5ff) : const Color(0xff1a1d30),
      onSurfaceVariant: dark
          ? const Color(0xffc7bfdc)
          : const Color(0xff61677c),
      outlineVariant: dark ? const Color(0xff303246) : const Color(0xffe6e8f0),
      surfaceContainerLow: dark
          ? const Color(0xff232635)
          : const Color(0xfff4f5f9),
      surfaceContainerHighest: dark
          ? const Color(0xff38374c)
          : const Color(0xffebe8f7),
      primaryContainer: dark
          ? const Color(0xff332f5c)
          : const Color(0xffeeecff),
      onPrimaryContainer: dark
          ? const Color(0xffece4ff)
          : const Color(0xff4936bc),
      secondaryContainer: dark
          ? const Color(0xff443367)
          : const Color(0xffebe5ff),
      onSecondaryContainer: dark
          ? const Color(0xfff3ecff)
          : const Color(0xff4925ad),
    );
  }
}
