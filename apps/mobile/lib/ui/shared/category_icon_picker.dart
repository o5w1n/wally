import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/wally_theme.dart';

/// The icons a category can have, as chips. [keyPrefix] names each chip.
class CategoryIconPicker extends StatelessWidget {
  const CategoryIconPicker({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.keyPrefix,
  });

  final String selected;
  final ValueChanged<String> onSelected;
  final String keyPrefix;

  /// Icon name to the label TalkBack reads (A11Y-2).
  static const Map<String, String> choices = {
    'category': 'Shapes',
    'shopping_basket': 'Basket',
    'restaurant': 'Plate and cutlery',
    'local_cafe': 'Cup',
    'directions_car': 'Car',
    'flight': 'Plane',
    'home': 'House',
    'bolt': 'Lightning bolt',
    'cell_tower': 'Phone mast',
    'shopping_bag': 'Shopping bag',
    'checkroom': 'Clothes hanger',
    'content_cut': 'Scissors',
    'local_pharmacy': 'Pharmacy',
    'fitness_center': 'Dumbbell',
    'school': 'School',
    'work': 'Briefcase',
    'church': 'Church',
    'child_care': 'Child',
    'pets': 'Paw',
    'card_giftcard': 'Gift',
    'movie': 'Film',
    'sports_soccer': 'Football',
    'savings': 'Piggy bank',
    'build': 'Spanner',
  };

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final MapEntry(key: name, value: label) in choices.entries)
          ChoiceChip(
            key: ValueKey('$keyPrefix$name'),
            tooltip: label,
            showCheckmark: false,
            label: Icon(
              categoryIconData(name),
              size: 20,
              semanticLabel: '$label icon',
            ),
            selected: selected == name,
            onSelected: (_) {
              HapticFeedback.selectionClick();
              onSelected(name);
            },
          ),
      ],
    );
  }
}
