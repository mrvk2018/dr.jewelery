/// Нормализация символов, если USB-сканер шлёт «как клавиатура» при русской раскладке ОС.
///
/// Физическая клавиша QWERTY → при RU активной печатается буква ЙЦУКЕН; обратный маппинг.
abstract final class HidRussianKeyboardLayout {
  static const Map<String, String> _cyrillicToLatin = {
    'й': 'q',
    'ц': 'w',
    'у': 'e',
    'к': 'r',
    'е': 't',
    'н': 'y',
    'г': 'u',
    'ш': 'i',
    'щ': 'o',
    'з': 'p',
    'х': '[',
    'ъ': ']',
    'ф': 'a',
    'ы': 's',
    'в': 'd',
    'а': 'f',
    'п': 'g',
    'р': 'h',
    'о': 'j',
    'л': 'k',
    'д': 'l',
    'ж': ';',
    'э': '\'',
    'я': 'z',
    'ч': 'x',
    'с': 'c',
    'м': 'v',
    'и': 'b',
    'т': 'n',
    'ь': 'm',
    'б': ',',
    'ю': '.',
    'ё': '`',
    'Й': 'Q',
    'Ц': 'W',
    'У': 'E',
    'К': 'R',
    'Е': 'T',
    'Н': 'Y',
    'Г': 'U',
    'Ш': 'I',
    'Щ': 'O',
    'З': 'P',
    'Х': '[',
    'Ъ': ']',
    'Ф': 'A',
    'Ы': 'S',
    'В': 'D',
    'А': 'F',
    'П': 'G',
    'Р': 'H',
    'О': 'J',
    'Л': 'K',
    'Д': 'L',
    'Ж': ';',
    'Э': '\'',
    'Я': 'Z',
    'Ч': 'X',
    'С': 'C',
    'М': 'V',
    'И': 'B',
    'Т': 'N',
    'Ь': 'M',
    'Б': ',',
    'Ю': '.',
    'Ё': '`',
  };

  /// Символы раскладки, которые часто ломают URL/UUID/JSON при RU.
  static const Map<String, String> _punctuationRuToEn = {
    '"': '@',
    '№': '#',
    ';': ':',
    ':': ';',
    '?': '&',
    '&': '?',
    '«': '<',
    '»': '>',
  };

  static String normalizeChar(String char) {
    if (char.isEmpty) return char;
    return _cyrillicToLatin[char] ??
        _punctuationRuToEn[char] ??
        char;
  }

  static String normalizePayload(String raw) {
    if (raw.isEmpty) return raw;
    final buffer = StringBuffer();
    for (final rune in raw.runes) {
      buffer.write(normalizeChar(String.fromCharCode(rune)));
    }
    return buffer.toString();
  }
}