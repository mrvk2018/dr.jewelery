/// Подстановка `{key}` в шаблонах локализации.
String formatL10n(String template, Map<String, Object?> params) {
  var out = template;
  for (final entry in params.entries) {
    out = out.replaceAll('{${entry.key}}', '${entry.value}');
  }
  return out;
}