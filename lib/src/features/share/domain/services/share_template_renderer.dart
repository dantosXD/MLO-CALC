class ShareTemplateRenderer {
  /// The canonical placeholder form for [key], e.g. `{{name}}`. Single source
  /// of truth so UI hints (tap-to-copy chips) can never drift from what
  /// [render] actually substitutes.
  static String placeholder(String key) => '{{$key}}';

  static String render(String template, Map<String, String> tokens) {
    var out = template;
    for (final entry in tokens.entries) {
      out = out.replaceAll(placeholder(entry.key), entry.value);
    }

    out = out.replaceAll(RegExp(r'\{\{[^}]+\}\}'), '');
    // Empty tokens leave dangling separators ("a | b |", "| |"), greetings ("Hi ,"),
    // or empty trailing em-dash ("—  ") — tidy per line.
    out = out.replaceAllMapped(
      RegExp(r'^(Hi|Hello|Dear)\s+,', multiLine: true),
      (m) => '${m.group(1)},',
    );
    out = out.replaceAll(RegExp(r'\s+—\s*(?=\n|$)'), '');
    out = out.replaceAll(RegExp(r'(?:[ \t]*\|[ \t]*){2,}'), ' | ');
    out = out.replaceAll(RegExp(r'^[ \t]*\|[ \t]*', multiLine: true), '');
    out = out.replaceAll(RegExp(r'[ \t]*\|[ \t]*$', multiLine: true), '');
    out = out.replaceAll(RegExp(r'[ \t]+\n'), '\n');
    out = out.replaceAll(RegExp(r'\n{3,}'), '\n\n');

    return out.trim();
  }
}
