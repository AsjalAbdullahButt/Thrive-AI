import 'package:flutter/widgets.dart';

/// Corner radius tokens.
abstract final class AppRadii {
  static const double card = 20;
  static const double small = 12;
  static const double pill = 50;

  static const BorderRadius cardRadius = BorderRadius.all(
    Radius.circular(card),
  );
  static const BorderRadius smallRadius = BorderRadius.all(
    Radius.circular(small),
  );
  static const BorderRadius pillRadius = BorderRadius.all(
    Radius.circular(pill),
  );
}
