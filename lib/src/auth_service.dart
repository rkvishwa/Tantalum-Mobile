import 'dart:convert';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/enums.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_config.dart';
import 'auth_logic.dart';
import 'models.dart';

class AuthService {
  AuthService({FlutterSecureStorage? secureStorage, Client? client})
    : storage = secureStorage ?? const FlutterSecureStorage(),
      client =
          client ??
          (Client()
            ..setEndpoint(AppConfig.endpoint)
            ..setProject(AppConfig.projectId)) {
    account = Account(this.client);
    functions = Functions(this.client);
  }

  static const _stateKey = 'auth.state';
  static const _verifierKey = 'auth.verifier';
  static const _expiresAtKey = 'auth.expiresAt';

  final FlutterSecureStorage storage;
  final Client client;
  late final Account account;
  late final Functions functions;

  Future<UserSession?> currentUser() async {
    try {
      final user = await account.get();
      return UserSession(id: user.$id, email: user.email, name: user.name);
    } catch (_) {
      return null;
    }
  }

  Future<Uri> createWebLoginUri() async {
    final verifier = createSecureToken(authVerifierBytes);
    final state = createSecureToken(authStateBytes);
    final expiresAt = DateTime.now().toUtc().add(const Duration(minutes: 5));

    await Future.wait([
      storage.write(key: _stateKey, value: state),
      storage.write(key: _verifierKey, value: verifier),
      storage.write(key: _expiresAtKey, value: expiresAt.toIso8601String()),
    ]);

    return buildWebLoginUri(
      state: state,
      challenge: createCodeChallenge(verifier),
    );
  }

  Future<UserSession> completeWebLogin(Uri callbackUri) async {
    final callback = parseAuthCallback(callbackUri);
    final pending = await _loadPendingAuth();
    validateAuthCallback(pending, callback, DateTime.now().toUtc());

    final exchange = await _executeFunction<Map<String, dynamic>>(
      AppConfig.authFunctionId,
      '/exchange',
      {
        'grantId': callback.grantId,
        'state': callback.state,
        'codeVerifier': pending.verifier,
      },
    );

    final userId = '${exchange['userId'] ?? ''}';
    final secret = '${exchange['secret'] ?? ''}';
    if (userId.isEmpty || secret.isEmpty) {
      throw StateError(
        'The login grant did not include a usable Appwrite token.',
      );
    }

    await account.createSession(userId: userId, secret: secret);
    await clearPendingAuth();
    final user = await account.get();
    return UserSession(id: user.$id, email: user.email, name: user.name);
  }

  Future<void> signOut() async {
    await clearPendingAuth();
    try {
      await account.deleteSession(sessionId: 'current');
    } catch (_) {
      // A missing or expired session is already signed out from the app's view.
    }
  }

  Future<void> clearPendingAuth() {
    return Future.wait([
      storage.delete(key: _stateKey),
      storage.delete(key: _verifierKey),
      storage.delete(key: _expiresAtKey),
    ]);
  }

  Future<PendingAuth> _loadPendingAuth() async {
    final values = await Future.wait([
      storage.read(key: _stateKey),
      storage.read(key: _verifierKey),
      storage.read(key: _expiresAtKey),
    ]);
    final state = values[0] ?? '';
    final verifier = values[1] ?? '';
    final expiresAt = DateTime.tryParse(values[2] ?? '')?.toUtc();
    if (!isBase64UrlToken(state) ||
        !isBase64UrlToken(verifier) ||
        expiresAt == null) {
      throw StateError(
        'No pending web login was found. Start web login again.',
      );
    }
    return PendingAuth(state: state, verifier: verifier, expiresAt: expiresAt);
  }

  Future<T> _executeFunction<T>(
    String functionId,
    String path,
    Map<String, Object?> payload,
  ) async {
    final execution = await functions.createExecution(
      functionId: functionId,
      body: jsonEncode(payload),
      xasync: false,
      path: path,
      method: ExecutionMethod.pOST,
      headers: {'content-type': 'application/json'},
    );
    final data = _parseExecution(execution);
    return data as T;
  }
}

Map<String, dynamic> _parseExecution(dynamic execution) {
  final body = '${execution.responseBody ?? execution.response ?? ''}';
  final parsed = jsonDecode(
    body.isEmpty
        ? '{"ok":false,"error":"Function returned an empty response."}'
        : body,
  );
  if (parsed is! Map<String, dynamic>) {
    throw StateError('Function returned an unreadable response.');
  }
  final statusCode =
      (execution.responseStatusCode ?? execution.statusCode ?? 0) as int;
  if (statusCode >= 400 || parsed['ok'] != true || parsed['data'] == null) {
    throw StateError('${parsed['error'] ?? 'Function execution failed.'}');
  }
  final data = parsed['data'];
  if (data is! Map<String, dynamic>) {
    throw StateError('Function returned unexpected data.');
  }
  return data;
}
