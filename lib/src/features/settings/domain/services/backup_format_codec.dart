import 'dart:convert';

/// Supported export/import serialization formats for MLO-Calc backups.
enum BackupFormat {
  json('JSON', 'json', 'application/json'),
  yaml('YAML', 'yaml', 'application/x-yaml');

  const BackupFormat(this.label, this.extension, this.mimeType);

  final String label;
  final String extension;
  final String mimeType;
}

/// Pure-Dart JSON and YAML encoder/decoder for full app configuration backups.
class BackupFormatCodec {
  const BackupFormatCodec._();

  static String encode(Map<String, dynamic> data, BackupFormat format) {
    return switch (format) {
      BackupFormat.json => const JsonEncoder.withIndent('  ').convert(data),
      BackupFormat.yaml => _encodeYamlRoot(data),
    };
  }

  static ({BackupFormat format, Map<String, dynamic> data}) decode(String raw) {
    var text = raw;
    if (text.startsWith('\uFEFF')) {
      text = text.substring(1);
    }
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Backup content is empty.');
    }

    if (trimmed.startsWith('{')) {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map) {
        throw const FormatException('JSON backup root must be an object.');
      }
      return (format: BackupFormat.json, data: _normalizeMap(decoded));
    }

    final yamlData = _YamlParser(text).parseRootMap();
    return (format: BackupFormat.yaml, data: yamlData);
  }

  static Map<String, dynamic> _normalizeMap(Map<dynamic, dynamic> raw) {
    final out = <String, dynamic>{};
    for (final entry in raw.entries) {
      out[entry.key.toString()] = _normalizeValue(entry.value);
    }
    return out;
  }

  static dynamic _normalizeValue(dynamic value) {
    if (value is Map) return _normalizeMap(value);
    if (value is List) return value.map(_normalizeValue).toList();
    return value;
  }

  // ── YAML Encoder ──────────────────────────────────────────────────────────

  static String _encodeYamlRoot(Map<String, dynamic> data) {
    if (data.isEmpty) return '{}\n';
    final buffer = StringBuffer();
    _writeYamlMap(buffer, data, 0);
    return buffer.toString();
  }

  static void _writeYamlMap(
    StringBuffer buffer,
    Map<String, dynamic> map,
    int indent,
  ) {
    final prefix = ' ' * indent;
    for (final entry in map.entries) {
      final key = _formatYamlKey(entry.key);
      final value = entry.value;
      if (value is Map) {
        if (value.isEmpty) {
          buffer.writeln('$prefix$key: {}');
        } else {
          buffer.writeln('$prefix$key:');
          _writeYamlMap(buffer, _normalizeMap(value), indent + 2);
        }
      } else if (value is List) {
        if (value.isEmpty) {
          buffer.writeln('$prefix$key: []');
        } else {
          buffer.writeln('$prefix$key:');
          _writeYamlList(buffer, value, indent + 2);
        }
      } else {
        buffer.writeln('$prefix$key: ${_formatYamlScalar(value)}');
      }
    }
  }

  static void _writeYamlList(
    StringBuffer buffer,
    List<dynamic> list,
    int indent,
  ) {
    final prefix = ' ' * indent;
    for (final item in list) {
      if (item is Map) {
        if (item.isEmpty) {
          buffer.writeln('$prefix- {}');
        } else {
          final normalized = _normalizeMap(item);
          final entries = normalized.entries.toList();
          final first = entries.first;
          final firstKey = _formatYamlKey(first.key);
          final firstVal = first.value;
          if (firstVal is Map) {
            if (firstVal.isEmpty) {
              buffer.writeln('$prefix- $firstKey: {}');
            } else {
              buffer.writeln('$prefix- $firstKey:');
              _writeYamlMap(buffer, _normalizeMap(firstVal), indent + 4);
            }
          } else if (firstVal is List) {
            if (firstVal.isEmpty) {
              buffer.writeln('$prefix- $firstKey: []');
            } else {
              buffer.writeln('$prefix- $firstKey:');
              _writeYamlList(buffer, firstVal, indent + 4);
            }
          } else {
            buffer.writeln(
              '$prefix- $firstKey: ${_formatYamlScalar(firstVal)}',
            );
          }
          if (entries.length > 1) {
            final rest = <String, dynamic>{
              for (final e in entries.skip(1)) e.key: e.value,
            };
            _writeYamlMap(buffer, rest, indent + 2);
          }
        }
      } else if (item is List) {
        if (item.isEmpty) {
          buffer.writeln('$prefix- []');
        } else {
          buffer.writeln('$prefix-');
          _writeYamlList(buffer, item, indent + 2);
        }
      } else {
        buffer.writeln('$prefix- ${_formatYamlScalar(item)}');
      }
    }
  }

  static String _formatYamlKey(String key) {
    if (_isSafePlainKey(key)) return key;
    return _quoteYamlString(key);
  }

  static bool _isSafePlainKey(String key) {
    if (key.isEmpty) return false;
    return RegExp(r'^[A-Za-z_][A-Za-z0-9_.\-]*$').hasMatch(key);
  }

  static String _formatYamlScalar(dynamic value) {
    if (value == null) return 'null';
    if (value is bool) return value ? 'true' : 'false';
    if (value is num) {
      if (value is double && !value.isFinite) return 'null';
      return value.toString();
    }
    final str = value.toString();
    if (_needsYamlQuoting(str)) {
      return _quoteYamlString(str);
    }
    return str;
  }

  static bool _needsYamlQuoting(String s) {
    if (s.isEmpty) return true;
    if (s != s.trim()) return true;
    final lower = s.toLowerCase();
    if (lower == 'null' ||
        lower == 'true' ||
        lower == 'false' ||
        lower == 'yes' ||
        lower == 'no' ||
        lower == 'on' ||
        lower == 'off' ||
        s == '~') {
      return true;
    }
    if (num.tryParse(s) != null) return true;
    if (RegExp(r'^0[0-9]+$').hasMatch(s)) return true;
    if (s.contains('\n') || s.contains('\r') || s.contains('\t')) return true;
    const specialChars =
        r':#[]{},&*?|>!%@`"'
        "'";
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (specialChars.contains(ch)) return true;
    }
    if (s.startsWith('-') || s.startsWith(' ')) return true;
    return false;
  }

  static String _quoteYamlString(String s) {
    final buf = StringBuffer('"');
    for (var i = 0; i < s.length; i++) {
      final code = s.codeUnitAt(i);
      switch (code) {
        case 0x22: // "
          buf.write(r'\"');
          break;
        case 0x5C: // \
          buf.write(r'\\');
          break;
        case 0x0A: // \n
          buf.write(r'\n');
          break;
        case 0x0D: // \r
          buf.write(r'\r');
          break;
        case 0x09: // \t
          buf.write(r'\t');
          break;
        default:
          if (code < 0x20) {
            buf.write('\\u${code.toRadixString(16).padLeft(4, '0')}');
          } else {
            buf.writeCharCode(code);
          }
      }
    }
    buf.write('"');
    return buf.toString();
  }
}

// ── YAML Parser ─────────────────────────────────────────────────────────────

class _YamlLine {
  const _YamlLine(this.indent, this.content, this.lineNumber);

  final int indent;
  final String content;
  final int lineNumber;
}

class _YamlParser {
  _YamlParser(String source) : _rawLines = const LineSplitter().convert(source);

  final List<String> _rawLines;
  late final List<_YamlLine> _lines = _preprocess();
  int _pos = 0;

  List<_YamlLine> _preprocess() {
    final result = <_YamlLine>[];
    for (var i = 0; i < _rawLines.length; i++) {
      final line = _rawLines[i];
      final stripped = _stripComment(line);
      final trimmedRight = stripped.trimRight();
      if (trimmedRight.trim().isEmpty) continue;
      final trimmed = trimmedRight.trim();
      if (trimmed == '---' || trimmed == '...') continue;
      var indent = 0;
      while (indent < trimmedRight.length && trimmedRight[indent] == ' ') {
        indent++;
      }
      if (indent < trimmedRight.length && trimmedRight[indent] == '\t') {
        throw FormatException(
          'Tabs are not allowed in YAML indentation (line ${i + 1}).',
        );
      }
      result.add(_YamlLine(indent, trimmedRight.substring(indent), i + 1));
    }
    return result;
  }

  Map<String, dynamic> parseRootMap() {
    if (_lines.isEmpty) {
      throw const FormatException('YAML backup has no content.');
    }
    if (_lines[0].content == '{}') {
      return <String, dynamic>{};
    }
    if (_lines[0].content.startsWith('{')) {
      final decoded = jsonDecode(_rawLines.join('\n'));
      if (decoded is Map) {
        return BackupFormatCodec._normalizeMap(decoded);
      }
    }
    final parsed = _parseBlock(_lines[0].indent);
    if (parsed is! Map<String, dynamic>) {
      throw const FormatException('YAML backup root must be a mapping.');
    }
    return parsed;
  }

  dynamic _parseBlock(int expectedIndent) {
    if (_pos >= _lines.length) return <String, dynamic>{};
    final line = _lines[_pos];
    if (_isListItem(line.content)) {
      return _parseList(expectedIndent);
    }
    return _parseMap(expectedIndent);
  }

  static bool _isListItem(String content) {
    return content == '-' || content.startsWith('- ');
  }

  Map<String, dynamic> _parseMap(int mapIndent) {
    final map = <String, dynamic>{};
    while (_pos < _lines.length) {
      final line = _lines[_pos];
      if (line.indent < mapIndent) break;
      if (line.indent > mapIndent) {
        throw FormatException(
          'Unexpected indentation on YAML line ${line.lineNumber}.',
        );
      }
      if (_isListItem(line.content)) break;

      final colonIdx = _findKeySeparator(line.content);
      if (colonIdx < 0) {
        throw FormatException(
          'Expected "key: value" on YAML line ${line.lineNumber}.',
        );
      }

      final rawKey = line.content.substring(0, colonIdx).trim();
      final key = _parseKey(rawKey, line.lineNumber);
      final rest = line.content.substring(colonIdx + 1).trim();
      _pos++;

      if (rest.isEmpty) {
        if (_pos < _lines.length &&
            (_lines[_pos].indent > mapIndent ||
                (_lines[_pos].indent == mapIndent &&
                    _isListItem(_lines[_pos].content)))) {
          map[key] = _parseBlock(_lines[_pos].indent);
        } else {
          map[key] = null;
        }
      } else if (_isBlockScalarHeader(rest)) {
        map[key] = _parseBlockScalar(rest, mapIndent);
      } else {
        map[key] = _parseInlineValue(rest);
      }
    }
    return map;
  }

  List<dynamic> _parseList(int listIndent) {
    final list = <dynamic>[];
    while (_pos < _lines.length) {
      final line = _lines[_pos];
      if (line.indent < listIndent) break;
      if (line.indent > listIndent) {
        throw FormatException(
          'Unexpected list indentation on YAML line ${line.lineNumber}.',
        );
      }
      if (!_isListItem(line.content)) break;

      final afterDash = line.content.length == 1
          ? ''
          : line.content.substring(2).trim();
      final itemIndent = line.indent + 2;
      _pos++;

      if (afterDash.isEmpty) {
        if (_pos < _lines.length && _lines[_pos].indent > listIndent) {
          list.add(_parseBlock(_lines[_pos].indent));
        } else {
          list.add(null);
        }
        continue;
      }

      final colonIdx = _findKeySeparator(afterDash);
      if (colonIdx >= 0) {
        // Map item starting on the `- ` line.
        final itemMap = <String, dynamic>{};
        final rawKey = afterDash.substring(0, colonIdx).trim();
        final key = _parseKey(rawKey, line.lineNumber);
        final rest = afterDash.substring(colonIdx + 1).trim();

        if (rest.isEmpty) {
          if (_pos < _lines.length &&
              (_lines[_pos].indent > itemIndent ||
                  (_lines[_pos].indent == itemIndent &&
                      _isListItem(_lines[_pos].content)))) {
            itemMap[key] = _parseBlock(_lines[_pos].indent);
          } else {
            itemMap[key] = null;
          }
        } else if (_isBlockScalarHeader(rest)) {
          itemMap[key] = _parseBlockScalar(rest, itemIndent);
        } else {
          itemMap[key] = _parseInlineValue(rest);
        }

        if (_pos < _lines.length &&
            _lines[_pos].indent == itemIndent &&
            !_isListItem(_lines[_pos].content)) {
          itemMap.addAll(_parseMap(itemIndent));
        }
        list.add(itemMap);
      } else if (_isBlockScalarHeader(afterDash)) {
        list.add(_parseBlockScalar(afterDash, listIndent));
      } else {
        list.add(_parseInlineValue(afterDash));
      }
    }
    return list;
  }

  static bool _isBlockScalarHeader(String s) {
    return s == '|' ||
        s == '|-' ||
        s == '|+' ||
        s == '>' ||
        s == '>-' ||
        s == '>+';
  }

  String _parseBlockScalar(String header, int parentIndent) {
    if (_pos >= _lines.length || _lines[_pos].indent <= parentIndent) {
      return '';
    }
    final firstLineNum = _lines[_pos].lineNumber;
    var rawIdx = firstLineNum - 1;
    final baseIndent = _lines[_pos].indent;
    final collected = <String>[];

    while (rawIdx < _rawLines.length) {
      final raw = _rawLines[rawIdx];
      if (raw.trim().isEmpty) {
        collected.add('');
        rawIdx++;
        continue;
      }
      var ind = 0;
      while (ind < raw.length && raw[ind] == ' ') {
        ind++;
      }
      if (ind < baseIndent) break;
      collected.add(raw.substring(baseIndent));
      rawIdx++;
    }

    // Advance _pos past all consumed lines.
    while (_pos < _lines.length && _lines[_pos].lineNumber <= rawIdx) {
      _pos++;
    }

    while (collected.isNotEmpty &&
        collected.last.isEmpty &&
        !header.endsWith('+')) {
      collected.removeLast();
    }

    final folded = header.startsWith('>');
    final joined = folded ? collected.join(' ') : collected.join('\n');
    if (header.endsWith('-')) return joined;
    return collected.isEmpty ? '' : '$joined\n';
  }

  String _parseKey(String rawKey, int lineNumber) {
    if (rawKey.isEmpty) {
      throw FormatException('Empty YAML key on line $lineNumber.');
    }
    if ((rawKey.startsWith('"') && rawKey.endsWith('"')) ||
        (rawKey.startsWith("'") && rawKey.endsWith("'"))) {
      return _parseQuotedString(rawKey);
    }
    return rawKey;
  }

  dynamic _parseInlineValue(String raw) {
    final s = raw.trim();
    if (s == '{}') return <String, dynamic>{};
    if (s == '[]') return <dynamic>[];
    if (s.startsWith('[') && s.endsWith(']')) {
      return _parseFlowList(s);
    }
    if (s.startsWith('{') && s.endsWith('}')) {
      return _parseFlowMap(s);
    }
    if ((s.startsWith('"') && s.endsWith('"')) ||
        (s.startsWith("'") && s.endsWith("'"))) {
      return _parseQuotedString(s);
    }
    if (s == 'null' || s == '~' || s == 'Null' || s == 'NULL') {
      return null;
    }
    if (s == 'true' || s == 'True' || s == 'TRUE') return true;
    if (s == 'false' || s == 'False' || s == 'FALSE') return false;

    final intVal = int.tryParse(s);
    if (intVal != null) return intVal;
    final doubleVal = double.tryParse(s);
    if (doubleVal != null && doubleVal.isFinite) return doubleVal;

    return s;
  }

  List<dynamic> _parseFlowList(String s) {
    final inner = s.substring(1, s.length - 1).trim();
    if (inner.isEmpty) return <dynamic>[];
    return _splitFlowItems(inner).map(_parseInlineValue).toList();
  }

  Map<String, dynamic> _parseFlowMap(String s) {
    final inner = s.substring(1, s.length - 1).trim();
    if (inner.isEmpty) return <String, dynamic>{};
    final map = <String, dynamic>{};
    for (final item in _splitFlowItems(inner)) {
      final sep = _findKeySeparator(item);
      if (sep < 0) {
        throw FormatException('Invalid flow map entry "$item".');
      }
      final key = _parseKey(item.substring(0, sep).trim(), 0);
      final val = _parseInlineValue(item.substring(sep + 1).trim());
      map[key] = val;
    }
    return map;
  }

  List<String> _splitFlowItems(String inner) {
    final items = <String>[];
    final buf = StringBuffer();
    var depth = 0;
    var inSingle = false;
    var inDouble = false;
    var escape = false;

    for (var i = 0; i < inner.length; i++) {
      final ch = inner[i];
      if (escape) {
        buf.write(ch);
        escape = false;
        continue;
      }
      if (inDouble && ch == r'\') {
        buf.write(ch);
        escape = true;
        continue;
      }
      if (ch == '"' && !inSingle) {
        inDouble = !inDouble;
        buf.write(ch);
        continue;
      }
      if (ch == "'" && !inDouble) {
        inSingle = !inSingle;
        buf.write(ch);
        continue;
      }
      if (!inSingle && !inDouble) {
        if (ch == '[' || ch == '{') depth++;
        if (ch == ']' || ch == '}') depth--;
        if (ch == ',' && depth == 0) {
          items.add(buf.toString().trim());
          buf.clear();
          continue;
        }
      }
      buf.write(ch);
    }
    final tail = buf.toString().trim();
    if (tail.isNotEmpty) items.add(tail);
    return items;
  }

  static int _findKeySeparator(String s) {
    var inSingle = false;
    var inDouble = false;
    var escape = false;
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (escape) {
        escape = false;
        continue;
      }
      if (inDouble && ch == r'\') {
        escape = true;
        continue;
      }
      if (ch == '"' && !inSingle) {
        inDouble = !inDouble;
        continue;
      }
      if (ch == "'" && !inDouble) {
        inSingle = !inSingle;
        continue;
      }
      if (!inSingle && !inDouble && ch == ':') {
        if (i + 1 == s.length || s[i + 1] == ' ' || s[i + 1] == '\t') {
          return i;
        }
      }
    }
    return -1;
  }

  static String _stripComment(String line) {
    var inSingle = false;
    var inDouble = false;
    var escape = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (escape) {
        escape = false;
        continue;
      }
      if (inDouble && ch == r'\') {
        escape = true;
        continue;
      }
      if (ch == '"' && !inSingle) {
        inDouble = !inDouble;
        continue;
      }
      if (ch == "'" && !inDouble) {
        inSingle = !inSingle;
        continue;
      }
      if (!inSingle && !inDouble && ch == '#') {
        if (i == 0 || line[i - 1] == ' ' || line[i - 1] == '\t') {
          return line.substring(0, i);
        }
      }
    }
    return line;
  }

  static String _parseQuotedString(String quoted) {
    if (quoted.length < 2) return quoted;
    final quote = quoted[0];
    final inner = quoted.substring(1, quoted.length - 1);
    if (quote == "'") {
      return inner.replaceAll("''", "'");
    }

    final buf = StringBuffer();
    for (var i = 0; i < inner.length; i++) {
      final ch = inner[i];
      if (ch != r'\' || i + 1 >= inner.length) {
        buf.write(ch);
        continue;
      }
      i++;
      switch (inner[i]) {
        case 'n':
          buf.write('\n');
          break;
        case 'r':
          buf.write('\r');
          break;
        case 't':
          buf.write('\t');
          break;
        case '"':
          buf.write('"');
          break;
        case r'\':
          buf.write(r'\');
          break;
        case '/':
          buf.write('/');
          break;
        case 'u':
          if (i + 4 < inner.length) {
            final hex = inner.substring(i + 1, i + 5);
            final code = int.tryParse(hex, radix: 16);
            if (code != null) {
              buf.writeCharCode(code);
              i += 4;
              break;
            }
          }
          buf.write(r'\u');
          break;
        default:
          buf.write(inner[i]);
      }
    }
    return buf.toString();
  }
}
