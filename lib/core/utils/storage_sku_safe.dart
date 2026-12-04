/// Имя файла в bucket `product-images/products/`: транслит кириллицы + ASCII-safe.
String transliterateCyrillicToLatin(String input) {
  if (input.isEmpty) return input;

  const multi = <String, String>{
    'щ': 'shch',
    'Щ': 'Shch',
    'ш': 'sh',
    'Ш': 'Sh',
    'ч': 'ch',
    'Ч': 'Ch',
    'ц': 'ts',
    'Ц': 'Ts',
    'х': 'kh',
    'Х': 'Kh',
    'ю': 'yu',
    'Ю': 'Yu',
    'я': 'ya',
    'Я': 'Ya',
    'ё': 'yo',
    'Ё': 'Yo',
    'ж': 'zh',
    'Ж': 'Zh',
  };

  const single = <String, String>{
    'а': 'a',
    'А': 'A',
    'б': 'b',
    'Б': 'B',
    'в': 'v',
    'В': 'V',
    'г': 'g',
    'Г': 'G',
    'д': 'd',
    'Д': 'D',
    'е': 'e',
    'Е': 'E',
    'з': 'z',
    'З': 'Z',
    'и': 'i',
    'И': 'I',
    'й': 'y',
    'Й': 'Y',
    'к': 'k',
    'К': 'K',
    'л': 'l',
    'Л': 'L',
    'м': 'm',
    'М': 'M',
    'н': 'n',
    'Н': 'N',
    'о': 'o',
    'О': 'O',
    'п': 'p',
    'П': 'P',
    'р': 'r',
    'Р': 'R',
    'с': 's',
    'С': 'S',
    'т': 't',
    'Т': 'T',
    'у': 'u',
    'У': 'U',
    'ф': 'f',
    'Ф': 'F',
    'ы': 'y',
    'Ы': 'Y',
    'э': 'e',
    'Э': 'E',
    'ъ': '',
    'Ъ': '',
    'ь': '',
    'Ь': '',
  };

  final out = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    out.write(multi[ch] ?? single[ch] ?? ch);
  }
  return out.toString();
}

String safeStorageSku(String sku) {
  final trimmed = sku.trim();
  if (trimmed.isEmpty) return '';
  final transliterated = transliterateCyrillicToLatin(trimmed);
  return transliterated.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]+'), '_');
}