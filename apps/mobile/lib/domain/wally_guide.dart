/// Guidance shown until the user dismisses it. [name] is stored in
/// `app_state.guides_seen`, so renaming a value shows that guide again.
enum WallyGuide { getStarted, safeToSpend, toSort, unrecognised }

/// Guides listed in a stored [guidesSeen] value; unknown names are ignored.
Set<WallyGuide> parseGuidesSeen(String guidesSeen) {
  final names = guidesSeen.split(',').toSet();
  return {
    for (final guide in WallyGuide.values)
      if (names.contains(guide.name)) guide,
  };
}
