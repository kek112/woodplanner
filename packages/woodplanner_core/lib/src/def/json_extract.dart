abstract final class JsonExtract {
  static final RegExp _fence =
      RegExp(r'```[A-Za-z]*[ \t]*\r?\n(.*?)```', dotAll: true);

  static String? extract(String text) {
    for (final m in _fence.allMatches(text)) {
      final body = m.group(1)!.trim();
      if (body.startsWith('{')) return body;
    }
    final a = text.indexOf('{');
    final b = text.lastIndexOf('}');
    return (a >= 0 && b > a) ? text.substring(a, b + 1) : null;
  }
}
