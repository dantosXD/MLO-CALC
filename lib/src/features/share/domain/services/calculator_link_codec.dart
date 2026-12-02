import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/calculator_provider.dart';
import 'package:loan_ranger/src/features/calculator/application/providers/layout_preference_provider.dart';
import 'package:loan_ranger/src/features/calculator/domain/models/escrow_unit.dart';
import 'package:loan_ranger/src/features/share/domain/models/shared_calculator_link.dart';

const String kDefaultWebAppBaseUrl = String.fromEnvironment(
  'WEB_APP_URL',
  defaultValue: 'https://mlotools.sustainablegrowthlabs.com',
);

/// Stateless encoder/decoder for shareable calculator setup links.
///
/// Link format: `<origin>/?c=<kind>&s=<unpaddedBase64UrlUtf8Json>`
/// Query parameters are used instead of URL fragments so links never collide
/// with Flutter Web's default `#/` hash URL strategy and survive SMS/email.
class CalculatorLinkCodec {
  const CalculatorLinkCodec._();

  static const int currentVersion = 1;
  static const int maxEncodedLength = 8192;

  static Uri resolveBaseUri({Uri? overrideBaseUri}) {
    if (overrideBaseUri != null) {
      return _stripQueryAndFragment(overrideBaseUri);
    }
    if (kIsWeb) {
      final base = Uri.base;
      if ((base.scheme == 'http' || base.scheme == 'https') &&
          base.host.isNotEmpty) {
        return _stripQueryAndFragment(base);
      }
    }
    return _stripQueryAndFragment(Uri.parse(kDefaultWebAppBaseUrl));
  }

  static Uri _stripQueryAndFragment(Uri uri) {
    return Uri(
      scheme: uri.scheme,
      userInfo: uri.userInfo.isEmpty ? null : uri.userInfo,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: uri.path.isEmpty ? '/' : uri.path,
    );
  }

  static Uri encode(SharedCalculatorPayload payload, {Uri? baseUri}) {
    final targetBase = resolveBaseUri(overrideBaseUri: baseUri);
    final envelope = <String, dynamic>{
      'v': currentVersion,
      'c': payload.kind.id,
      if (payload.data.isNotEmpty) 'd': payload.data,
    };

    final encoded = payload.data.isEmpty
        ? null
        : base64Url
              .encode(utf8.encode(jsonEncode(envelope)))
              .replaceAll('=', '');

    return targetBase.replace(
      queryParameters: <String, String>{
        'c': payload.kind.id,
        if (encoded != null && encoded.isNotEmpty) 's': encoded,
      },
    );
  }

  static Uri encodeMainCalculator({
    required SharedCalculatorKind kind,
    required CalculatorProvider calculator,
    LayoutPreferenceProvider? layout,
    EscrowUnitPreferences? escrowUnits,
    double? balloonYears,
    Uri? baseUri,
  }) {
    final setup = MainCalculatorSetupData.fromProviders(
      calculator,
      layout: layout,
      escrowUnits: escrowUnits,
      balloonYears: balloonYears,
    );
    return encode(
      SharedCalculatorPayload(kind: kind, data: setup.toCompactJson()),
      baseUri: baseUri,
    );
  }

  static SharedCalculatorPayload? parseUri(Uri? uri) {
    if (uri == null) return null;

    try {
      var params = uri.queryParameters;
      if (!params.containsKey('s') &&
          !params.containsKey('c') &&
          uri.fragment.isNotEmpty) {
        final fragParams = _extractFragmentQueryParams(uri.fragment);
        if (fragParams != null) {
          params = fragParams;
        }
      }

      final rawState = params['s']?.trim();
      final rawKind = params['c']?.trim();

      if (rawState != null && rawState.isNotEmpty) {
        if (rawState.length > maxEncodedLength) return null;

        final normalized = base64Url.normalize(rawState);
        final decodedJson = utf8.decode(base64Url.decode(normalized));
        final decoded = jsonDecode(decodedJson);
        if (decoded is! Map) return null;

        final version = decoded['v'];
        if (version != currentVersion) return null;

        final kindId = decoded['c'] is String
            ? decoded['c'] as String
            : rawKind;
        final kind = SharedCalculatorKind.fromId(kindId);
        if (kind == null) return null;

        final rawData = decoded['d'];
        final data = rawData is Map
            ? Map<String, dynamic>.from(rawData)
            : const <String, dynamic>{};

        return SharedCalculatorPayload(kind: kind, data: data);
      }

      final kind = SharedCalculatorKind.fromId(rawKind);
      if (kind != null) {
        return SharedCalculatorPayload(kind: kind);
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  static Map<String, String>? _extractFragmentQueryParams(String fragment) {
    final qIndex = fragment.indexOf('?');
    final queryPart = qIndex >= 0 ? fragment.substring(qIndex + 1) : fragment;
    if (queryPart.isEmpty || !queryPart.contains('=')) return null;
    try {
      return Uri.splitQueryString(queryPart);
    } catch (_) {
      return null;
    }
  }
}
