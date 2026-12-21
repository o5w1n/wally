/// Merchant acronyms that keep their capitals. Short given names such as
/// `AMA` or `YAW` must still be title-cased, so length alone can't decide.
const _keptAcronyms = {
  'ADB',
  'AT',
  'CBG',
  'DSTV',
  'ECG',
  'GCB',
  'GOIL',
  'GRA',
  'GTV',
  'GWCL',
  'KFC',
  'MTN',
  'NHIS',
  'NIB',
  'SIC',
  'SSNIT',
  'UBA',
  'UMB',
  'VRA',
};

/// `KOFI ADJEI MENSAH` becomes `Kofi Adjei Mensah`. Known acronyms such as
/// `MTN` or `ECG`, and vowel-less tokens, stay as they are; a name with any
/// lowercase letter is left untouched. Display only: the stored name never
/// changes.
String displayName(String raw) {
  final name = raw.trim();
  if (name != name.toUpperCase()) return name;
  return name
      .split(RegExp(r'\s+'))
      .map((word) {
        final letters = word.replaceAll(RegExp(r'[^A-Za-z]'), '');
        if (_keptAcronyms.contains(letters) ||
            !letters.contains(RegExp('[AEIOUY]'))) {
          return word;
        }
        return word.toLowerCase().replaceFirstMapped(
          RegExp('[a-z]'),
          (m) => m[0]!.toUpperCase(),
        );
      })
      .join(' ');
}
