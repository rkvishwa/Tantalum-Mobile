import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'app_config.dart';

const authStateBytes = 24;
const authVerifierBytes = 32;

class PendingAuth {
  const PendingAuth({
    required this.state,
    required this.verifier,
    required this.expiresAt,
  });

  final String state;
  final String verifier;
  final DateTime expiresAt;

  bool isExpired(DateTime now) => !expiresAt.isAfter(now);
}

class AuthCallback {
  const AuthCallback({required this.grantId, required this.state});

  final String grantId;
  final String state;
}

bool isMobileAuthCallback(Uri uri) {
  return uri.scheme == AppConfig.callbackScheme &&
      uri.host == 'auth' &&
      uri.path == '/callback';
}

AuthCallback parseAuthCallback(Uri uri) {
  if (!isMobileAuthCallback(uri)) {
    throw const FormatException('Unsupported login callback.');
  }
  final grantId =
      uri.queryParameters['grant'] ?? uri.queryParameters['grantId'] ?? '';
  final state = uri.queryParameters['state'] ?? '';
  if (!RegExp(r'^dg_[a-f0-9]{36}$').hasMatch(grantId)) {
    throw const FormatException('Login callback is missing a valid grant.');
  }
  if (!isBase64UrlToken(state)) {
    throw const FormatException('Login callback is missing a valid state.');
  }
  return AuthCallback(grantId: grantId, state: state);
}

void validateAuthCallback(
  PendingAuth pending,
  AuthCallback callback,
  DateTime now,
) {
  if (pending.isExpired(now)) {
    throw StateError('The login request expired. Start web login again.');
  }
  if (pending.state != callback.state) {
    throw StateError('Login state did not match. Start web login again.');
  }
}

String createCodeChallenge(String verifier) {
  return base64UrlNoPadding(sha256.convert(utf8.encode(verifier)).bytes);
}

String createSecureToken(int byteCount, {Random? random}) {
  final generator = random ?? Random.secure();
  final bytes = List<int>.generate(byteCount, (_) => generator.nextInt(256));
  return base64UrlNoPadding(bytes);
}

String base64UrlNoPadding(List<int> bytes) {
  return base64Url.encode(bytes).replaceAll('=', '');
}

bool isBase64UrlToken(String value) {
  return RegExp(r'^[A-Za-z0-9_-]{16,256}$').hasMatch(value);
}

Uri buildWebLoginUri({
  required String state,
  required String challenge,
  String webAppUrl = AppConfig.webAppUrl,
}) {
  final base = Uri.parse(webAppUrl);
  return base.replace(
    path: '/auth/mobile',
    queryParameters: {
      'state': state,
      'challenge': challenge,
      'scheme': AppConfig.callbackScheme,
    },
  );
}
