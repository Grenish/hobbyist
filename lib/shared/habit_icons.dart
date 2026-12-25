import 'package:material_ui/material_ui.dart' show Icons;
import 'package:flutter/widgets.dart';

/// One set for both platforms: Apple's symbols can't ship in a Flutter font,
/// and the open Cupertino set has no dumbbell, walker or plate.
const habitIconData = <String, IconData>{
  'exercise': Icons.fitness_center_rounded,
  'walk': Icons.directions_walk_rounded,
  'heart': Icons.favorite_rounded,
  'sleep': Icons.bedtime_rounded,
  'water': Icons.water_drop_rounded,
  'food': Icons.restaurant_rounded,
  'book': Icons.menu_book_rounded,
  'skill': Icons.school_rounded,
  'write': Icons.edit_rounded,
  'code': Icons.code_rounded,
  'music': Icons.music_note_rounded,
  'art': Icons.palette_rounded,
  'money': Icons.savings_rounded,
  'business': Icons.storefront_rounded,
  'people': Icons.group_rounded,
  'star': Icons.star_rounded,
};

IconData iconOf(String key) => habitIconData[key] ?? Icons.star_rounded;
