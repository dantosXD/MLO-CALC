import 'dart:convert';

import 'package:flutter/foundation.dart';

/// RFC 6901 JSON Pointer utility for A2UI component data bindings.
class A2UiJsonPointer {
  const A2UiJsonPointer._();

  static List<String> parse(String pointer) {
    final trimmed = pointer.trim();
    if (trimmed.isEmpty || trimmed == '/') return const <String>[];
    final stripped = trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
    return stripped
        .split('/')
        .map((seg) => seg.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList(growable: false);
  }

  static dynamic read(Map<String, dynamic> model, String pointer) {
    final segments = parse(pointer);
    if (segments.isEmpty) return model;
    dynamic cur = model;
    for (final seg in segments) {
      if (cur is Map) {
        if (!cur.containsKey(seg)) return null;
        cur = cur[seg];
      } else if (cur is List) {
        final idx = int.tryParse(seg);
        if (idx == null || idx < 0 || idx >= cur.length) return null;
        cur = cur[idx];
      } else {
        return null;
      }
    }
    return cur;
  }

  static Map<String, dynamic> write(
    Map<String, dynamic> model,
    String pointer,
    dynamic value,
  ) {
    final root = jsonDecode(jsonEncode(model)) as Map<String, dynamic>;
    final segments = parse(pointer);
    if (segments.isEmpty) {
      if (value is Map) {
        return Map<String, dynamic>.from(value);
      }
      return root;
    }

    dynamic cur = root;
    for (var i = 0; i < segments.length - 1; i++) {
      final seg = segments[i];
      if (cur is Map<String, dynamic>) {
        if (cur[seg] is! Map) {
          cur[seg] = <String, dynamic>{};
        }
        cur = cur[seg];
      } else {
        return root;
      }
    }

    if (cur is Map<String, dynamic>) {
      cur[segments.last] = (value is Map || value is List)
          ? jsonDecode(jsonEncode(value))
          : value;
    }
    return root;
  }

  /// Resolves an A2UI BoundValue (`@path`, `path`, `literalString`,
  /// `literalNumber`, `literalBoolean`, or `{{/path}}` template strings).
  static dynamic resolveBoundValue(dynamic raw, Map<String, dynamic> model) {
    if (raw is Map) {
      final path = (raw['@path'] as String?) ?? (raw['path'] as String?);
      if (path != null && path.trim().isNotEmpty) {
        final resolved = read(model, path);
        if (resolved != null) return resolved;
      }
      if (raw.containsKey('literalString')) return raw['literalString'];
      if (raw.containsKey('literalNumber')) return raw['literalNumber'];
      if (raw.containsKey('literalBoolean')) return raw['literalBoolean'];
      return null;
    }

    if (raw is String && raw.contains('{{')) {
      return raw.replaceAllMapped(RegExp(r'\{\{(/[^}]+)\}\}'), (match) {
        final pointer = match.group(1);
        if (pointer == null) return match.group(0) ?? '';
        final resolved = read(model, pointer);
        return resolved?.toString() ?? '';
      });
    }

    return raw;
  }
}

/// Declarative A2UI component node in a surface's adjacency list.
@immutable
class A2UiComponent {
  const A2UiComponent({
    required this.id,
    required this.component,
    this.properties = const <String, dynamic>{},
    this.childrenIds = const <String>[],
  });

  final String id;
  final String component;
  final Map<String, dynamic> properties;
  final List<String> childrenIds;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'component': component,
    'properties': properties,
    if (childrenIds.isNotEmpty)
      'children': <String, dynamic>{'explicitList': childrenIds},
  };

  factory A2UiComponent.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final rawComponent = json['component'];

    var componentName = 'Text';
    var props = <String, dynamic>{};
    final children = <String>[];

    void addChildrenFrom(Object? rawChildren) {
      if (rawChildren is List) {
        for (final item in rawChildren) {
          final s = item?.toString().trim() ?? '';
          if (s.isNotEmpty) children.add(s);
        }
      } else if (rawChildren is Map) {
        final explicit = rawChildren['explicitList'];
        if (explicit is List) {
          for (final item in explicit) {
            final s = item?.toString().trim() ?? '';
            if (s.isNotEmpty) children.add(s);
          }
        }
      }
    }

    if (rawComponent is String && rawComponent.trim().isNotEmpty) {
      componentName = rawComponent.trim();
      final rawProps = json['properties'];
      if (rawProps is Map) {
        props = Map<String, dynamic>.from(rawProps);
      } else {
        // Allow flat keys directly on the component definition if `properties` was omitted.
        for (final entry in json.entries) {
          if (entry.key == 'id' ||
              entry.key == 'component' ||
              entry.key == 'children' ||
              entry.key == 'child') {
            continue;
          }
          props[entry.key] = entry.value;
        }
      }
      addChildrenFrom(json['children']);
      final singleChild = json['child']?.toString().trim();
      if (singleChild != null && singleChild.isNotEmpty) {
        children.add(singleChild);
      }
      addChildrenFrom(props['children']);
    } else if (rawComponent is Map && rawComponent.isNotEmpty) {
      // Official A2UI nested format: {id, component: {'Column': {children: ...}}}
      final firstEntry = rawComponent.entries.first;
      componentName = firstEntry.key.toString();
      if (firstEntry.value is Map) {
        props = Map<String, dynamic>.from(firstEntry.value as Map);
      }
      addChildrenFrom(props['children']);
      addChildrenFrom(json['children']);
      final singleChild =
          props['child']?.toString().trim() ?? json['child']?.toString().trim();
      if (singleChild != null && singleChild.isNotEmpty) {
        children.add(singleChild);
      }
    }

    return A2UiComponent(
      id: id,
      component: componentName,
      properties: props,
      childrenIds: children,
    );
  }
}

/// Complete state of an A2UI generative UI surface.
@immutable
class A2UiSurfaceState {
  const A2UiSurfaceState({
    required this.surfaceId,
    this.rootId,
    this.catalogId,
    this.title,
    this.components = const <String, A2UiComponent>{},
    this.dataModel = const <String, dynamic>{},
    this.isReady = false,
  });

  final String surfaceId;
  final String? rootId;
  final String? catalogId;
  final String? title;
  final Map<String, A2UiComponent> components;
  final Map<String, dynamic> dataModel;
  final bool isReady;

  A2UiSurfaceState copyWith({
    String? surfaceId,
    String? rootId,
    String? catalogId,
    String? title,
    Map<String, A2UiComponent>? components,
    Map<String, dynamic>? dataModel,
    bool? isReady,
  }) {
    return A2UiSurfaceState(
      surfaceId: surfaceId ?? this.surfaceId,
      rootId: rootId ?? this.rootId,
      catalogId: catalogId ?? this.catalogId,
      title: title ?? this.title,
      components: components ?? this.components,
      dataModel: dataModel ?? this.dataModel,
      isReady: isReady ?? this.isReady,
    );
  }

  /// Applies an A2UI protocol message (`surfaceUpdate`, `createSurface`,
  /// `dataModelUpdate`, `dataModel`, `beginRendering`, `deleteSurface`).
  A2UiSurfaceState applyMessage(Map<String, dynamic> message) {
    var next = this;

    final surfaceUpdateRaw =
        message['surfaceUpdate'] ?? message['createSurface'];
    if (surfaceUpdateRaw is Map) {
      final update = Map<String, dynamic>.from(surfaceUpdateRaw);
      final updatedComponents = Map<String, A2UiComponent>.from(
        next.components,
      );
      final rawComps = update['components'];
      if (rawComps is List) {
        for (final item in rawComps) {
          if (item is Map) {
            final comp = A2UiComponent.fromJson(
              Map<String, dynamic>.from(item),
            );
            if (comp.id.isNotEmpty) {
              updatedComponents[comp.id] = comp;
            }
          }
        }
      }
      final nextRoot = (update['root'] as String?)?.trim();
      final nextTitle = (update['title'] as String?)?.trim();
      final nextCatalog = (update['catalogId'] as String?)?.trim();
      next = next.copyWith(
        components: updatedComponents,
        rootId: (nextRoot != null && nextRoot.isNotEmpty)
            ? nextRoot
            : next.rootId,
        title: (nextTitle != null && nextTitle.isNotEmpty)
            ? nextTitle
            : next.title,
        catalogId: (nextCatalog != null && nextCatalog.isNotEmpty)
            ? nextCatalog
            : next.catalogId,
      );
    }

    final dmRaw = message['dataModelUpdate'] ?? message['dataModel'];
    if (dmRaw is Map) {
      final dm = Map<String, dynamic>.from(dmRaw);
      final path = (dm['path'] as String?)?.trim() ?? '/';
      var updatedModel = Map<String, dynamic>.from(next.dataModel);

      if (dm.containsKey('value')) {
        final val = dm['value'];
        if ((path.isEmpty || path == '/') && val is Map) {
          updatedModel.addAll(Map<String, dynamic>.from(val));
        } else {
          updatedModel = A2UiJsonPointer.write(updatedModel, path, val);
        }
      } else if (dm['contents'] is List) {
        final parsedContents = _parseDataContents(dm['contents'] as List);
        if (path.isEmpty || path == '/') {
          updatedModel.addAll(parsedContents);
        } else {
          updatedModel = A2UiJsonPointer.write(
            updatedModel,
            path,
            parsedContents,
          );
        }
      }
      next = next.copyWith(dataModel: updatedModel);
    }

    final beginRaw = message['beginRendering'];
    if (beginRaw is Map) {
      final begin = Map<String, dynamic>.from(beginRaw);
      final root = (begin['root'] as String?)?.trim();
      final catalog = (begin['catalogId'] as String?)?.trim();
      final title = (begin['title'] as String?)?.trim();
      next = next.copyWith(
        rootId: (root != null && root.isNotEmpty) ? root : next.rootId,
        catalogId: (catalog != null && catalog.isNotEmpty)
            ? catalog
            : next.catalogId,
        title: (title != null && title.isNotEmpty) ? title : next.title,
        isReady: true,
      );
    }

    if (message.containsKey('deleteSurface')) {
      next = next.copyWith(
        isReady: false,
        components: const <String, A2UiComponent>{},
      );
    }

    return next;
  }

  /// Updates a single JSON Pointer path inside [dataModel].
  A2UiSurfaceState withDataValue(String jsonPointer, dynamic value) {
    return copyWith(
      dataModel: A2UiJsonPointer.write(dataModel, jsonPointer, value),
    );
  }

  static Map<String, dynamic> _parseDataContents(List<dynamic> contents) {
    final out = <String, dynamic>{};
    for (final item in contents) {
      if (item is! Map) continue;
      final key = (item['key'] as String?)?.trim();
      if (key == null || key.isEmpty) continue;
      if (item.containsKey('valueString')) {
        out[key] = item['valueString'];
      } else if (item.containsKey('valueNumber')) {
        out[key] = item['valueNumber'];
      } else if (item.containsKey('valueBoolean')) {
        out[key] = item['valueBoolean'];
      } else if (item['valueMap'] is List) {
        out[key] = _parseDataContents(item['valueMap'] as List);
      } else if (item.containsKey('value')) {
        out[key] = item['value'];
      }
    }
    return out;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'surfaceId': surfaceId,
    'rootId': rootId,
    'catalogId': catalogId,
    'title': title,
    'components': components.values.map((c) => c.toJson()).toList(),
    'dataModel': dataModel,
    'isReady': isReady,
  };

  factory A2UiSurfaceState.fromJson(Map<String, dynamic> json) {
    final comps = <String, A2UiComponent>{};
    final rawComps = json['components'];
    if (rawComps is List) {
      for (final item in rawComps) {
        if (item is Map) {
          final comp = A2UiComponent.fromJson(Map<String, dynamic>.from(item));
          if (comp.id.isNotEmpty) {
            comps[comp.id] = comp;
          }
        }
      }
    } else if (rawComps is Map) {
      for (final entry in rawComps.entries) {
        if (entry.value is Map) {
          final comp = A2UiComponent.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          if (comp.id.isNotEmpty) {
            comps[comp.id] = comp;
          }
        }
      }
    }

    final rawData = json['dataModel'];
    return A2UiSurfaceState(
      surfaceId: (json['surfaceId'] as String?) ?? 'surface',
      rootId: json['rootId'] as String?,
      catalogId: json['catalogId'] as String?,
      title: json['title'] as String?,
      components: comps,
      dataModel: rawData is Map
          ? Map<String, dynamic>.from(rawData)
          : const <String, dynamic>{},
      isReady: json['isReady'] as bool? ?? true,
    );
  }
}

/// Client-to-agent event emitted when a user taps an A2UI action button.
@immutable
class A2UiUserAction {
  const A2UiUserAction({
    required this.surfaceId,
    required this.sourceComponentId,
    required this.actionName,
    this.context = const <String, dynamic>{},
    this.dataModel = const <String, dynamic>{},
    this.navigateToScreen,
    required this.timestamp,
  });

  final String surfaceId;
  final String sourceComponentId;
  final String actionName;
  final Map<String, dynamic> context;
  final Map<String, dynamic> dataModel;
  final String? navigateToScreen;
  final DateTime timestamp;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'userAction': <String, dynamic>{
      'name': actionName,
      'surfaceId': surfaceId,
      'sourceComponentId': sourceComponentId,
      'timestamp': timestamp.toUtc().toIso8601String(),
      'context': context,
    },
  };
}
