import 'dart:async';

import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:universal_platform/universal_platform.dart';

final _logger = Logger('flutter_autofill_service');

enum AutofillServiceStatus {
  unsupported,
  disabled,
  enabled,
}

class PwDataset {
  PwDataset({
    required this.label,
    required this.username,
    this.email = '',
    this.phone = '',
    required this.password,
  });
  String label;
  String username;
  String email;
  String phone;
  String password;
}

class AutofillPreferences {
  AutofillPreferences({
    required this.enableDebug,
    this.enableSaving = true,
    this.enableIMERequests = true,
    this.blockedTargets = const [],
  });

  factory AutofillPreferences.fromJson(Map<dynamic, dynamic> json) =>
      AutofillPreferences(
        enableDebug: json['enableDebug'] as bool,
        enableSaving: json['enableSaving'] as bool? ?? true,
        enableIMERequests: json['enableIMERequests'] as bool? ?? true,
        blockedTargets: (json['blockedTargets'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
      );

  final bool enableDebug;
  final bool enableSaving;
  final bool enableIMERequests;
  final List<String> blockedTargets;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'enableDebug': enableDebug,
        'enableSaving': enableSaving,
        'enableIMERequests': enableIMERequests,
        'blockedTargets': blockedTargets,
      };
}

class AutofillService {
  factory AutofillService() => _instance;

  AutofillService._();

  static const MethodChannel _channel =
      MethodChannel('com.keevault/flutter_autofill_service');

  static final _instance = AutofillService._();

  Future<bool> get hasAutofillServicesSupport async {
    if (!UniversalPlatform.isAndroid) {
      return false;
    }
    final result =
        await _channel.invokeMethod<bool>('hasAutofillServicesSupport');
    return result ?? false;
  }

  Future<bool> get fillRequestedAutomatic async {
    return (await _channel.invokeMethod<bool>('fillRequestedAutomatic')) ==
        true;
  }

  Future<bool> get fillRequestedInteractive async {
    return (await _channel.invokeMethod<bool>('fillRequestedInteractive')) ==
        true;
  }

  Future<bool> get fillRequestedGenerate async {
    return (await _channel.invokeMethod<bool>('fillRequestedGenerate')) == true;
  }

  Future<bool> get fillRequestedNever async {
    return (await _channel.invokeMethod<bool>('fillRequestedNever')) == true;
  }

  Future<AutofillMetadata?> get autofillMetadata async {
    final result = await _channel
        .invokeMethod<Map<dynamic, dynamic>>('getAutofillMetadata');
    _logger.fine(
        'Got AutofillMetadata packageNames: ${result?['packageNames']}, webDomains: ${result?['webDomains']}, compatMode: ${result?['saveInfo']?['isCompatMode']}');
    if (result == null) {
      return null;
    }
    return AutofillMetadata.fromJson(result);
  }

  Future<AutofillServiceStatus> get status async {
    if (!UniversalPlatform.isAndroid) {
      return AutofillServiceStatus.unsupported;
    }
    final enabled =
        await _channel.invokeMethod<bool>('hasEnabledAutofillServices');
    if (enabled == null) {
      return AutofillServiceStatus.unsupported;
    } else if (enabled) {
      return AutofillServiceStatus.enabled;
    } else {
      return AutofillServiceStatus.disabled;
    }
  }

  Future<AutofillPreferences> get preferences async {
    final json =
        await (_channel.invokeMapMethod<String, dynamic>('getPreferences'));
    _logger.fine('Got preferences $json');
    if (json == null) {
      return AutofillPreferences(enableDebug: false);
    }
    return AutofillPreferences.fromJson(json);
  }

  Future<bool> requestSetAutofillService() async {
    return (await _channel.invokeMethod<bool>('requestSetAutofillService')) ??
        false;
  }

  Future<bool> resultWithDataset({
    String? label,
    String? username,
    String? email,
    String? phone,
    String? password,
  }) async {
    return (await _channel
            .invokeMethod<bool>('resultWithDataset', <String, dynamic>{
          'label': label,
          'username': username,
          'email': email,
          'phone': phone,
          'password': password,
        })) ??
        false;
  }

  Future<bool> resultWithDatasets(List<PwDataset>? datasets) async {
    return (await _channel.invokeMethod<bool>('resultWithDatasets', {
          'datasets': datasets
              ?.map((d) => <String, dynamic>{
                    'label': d.label,
                    'username': d.username,
                    'email': d.email,
                    'phone': d.phone,
                    'password': d.password,
                  })
              .toList(growable: false)
        })) ??
        false;
  }

  Future<void> disableAutofillServices() async {
    return await _channel.invokeMethod('disableAutofillServices');
  }

  Future<void> setPreferences(AutofillPreferences preferences) async {
    _logger.fine('set prefs to ${preferences.toJson()}');
    await _channel.invokeMethod<void>(
        'setPreferences', {'preferences': preferences.toJson()});
  }

  Future<void> onSaveComplete() async {
    return (await _channel.invokeMethod<void>('onSaveComplete'));
  }

  Future<void> cancelAutofill() async {
    await _channel.invokeMethod<void>('cancelAutofill');
  }
}

/// Classification of an autofillable form as detected on Android.
enum AutofillFormKind {
  signup,
  login,
  unknown;

  static AutofillFormKind fromString(String? value) {
    switch (value) {
      case 'signup':
        return AutofillFormKind.signup;
      case 'login':
        return AutofillFormKind.login;
      default:
        return AutofillFormKind.unknown;
    }
  }
}

class AutofillMetadata {
  AutofillMetadata({
    required this.packageNames,
    required this.webDomains,
    required this.saveInfo,
    this.focusedField,
    this.isPasswordFieldFocused = false,
    this.formKind = AutofillFormKind.unknown,
  });
  factory AutofillMetadata.fromJson(Map<dynamic, dynamic> json) {
    final saveInfoJson = json['saveInfo'] as Map<dynamic, dynamic>?;
    return AutofillMetadata(
      packageNames: (json['packageNames'] as Iterable)
          .map((dynamic e) => e as String)
          .toSet(),
      webDomains: ((json['webDomains'] as Iterable?)
              ?.map((dynamic e) =>
                  AutofillWebDomain.fromJson(e as Map<dynamic, dynamic>))
              .toSet()) ??
          {},
      saveInfo:
          saveInfoJson != null ? SaveInfoMetadata.fromJson(saveInfoJson) : null,
      focusedField: json['focusedField'] as String?,
      isPasswordFieldFocused:
          (json['isPasswordFieldFocused'] as bool?) ?? false,
      formKind: AutofillFormKind.fromString(json['formKind'] as String?),
    );
  }

  final Set<String> packageNames;
  final Set<AutofillWebDomain> webDomains;
  final SaveInfoMetadata? saveInfo;
  final String? focusedField;
  final bool isPasswordFieldFocused;
  final AutofillFormKind formKind;

  @override
  String toString() => toJson().toString();

  Map<String, Object?> toJson() => {
        'packageNames': packageNames,
        'webDomains': webDomains.map((e) => e.toJson()),
        'saveInfo': saveInfo,
        if (focusedField != null) 'focusedField': focusedField,
        'isPasswordFieldFocused': isPasswordFieldFocused,
        'formKind': formKind.name,
      };
}

class SaveInfoMetadata {
  SaveInfoMetadata({
    this.username,
    this.email,
    this.phone,
    this.password,
    this.isCompatMode,
  });

  factory SaveInfoMetadata.fromJson(Map<dynamic, dynamic> json) =>
      SaveInfoMetadata(
        username: json['username'] as String?,
        email: json['email'] as String?,
        phone: json['phone'] as String?,
        password: json['password'] as String?,
        isCompatMode: json['isCompatMode'] as bool?,
      );

  final String? username;
  final String? email;
  final String? phone;
  final String? password;
  final bool? isCompatMode;

  @override
  String toString() => toJson().toString();

  Map<String, Object> toJson() => {
        if (username != null) 'username': username!,
        if (email != null) 'email': email!,
        if (phone != null) 'phone': phone!,
        if (password != null) 'password': password!,
        if (isCompatMode != null) 'isCompatMode': isCompatMode!,
      };
}

class AutofillWebDomain {
  AutofillWebDomain({this.scheme, required this.domain});

  factory AutofillWebDomain.fromJson(Map<dynamic, dynamic> json) =>
      AutofillWebDomain(
        scheme: json['scheme'] as String?,
        domain: json['domain'] as String,
      );

  final String? scheme;
  final String domain;

  @override
  String toString() => toJson().toString();

  Map<String, Object> toJson() => {
        if (scheme != null) 'scheme': scheme!,
        'domain': domain,
      };
}
