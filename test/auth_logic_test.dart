import 'package:flutter_test/flutter_test.dart';
import 'package:tantalum_mobile/src/auth_logic.dart';

void main() {
  test('builds and validates mobile auth callback', () {
    final callbackUri = Uri.parse(
      'tantalum-mobile://auth/callback?grant=dg_1234567890abcdef1234567890abcdef1234&state=abcdefghijklmnop',
    );

    expect(isMobileAuthCallback(callbackUri), isTrue);
    final callback = parseAuthCallback(callbackUri);
    expect(callback.grantId, 'dg_1234567890abcdef1234567890abcdef1234');
    expect(callback.state, 'abcdefghijklmnop');
  });

  test('rejects mismatched or expired callback state', () {
    final pending = PendingAuth(
      state: 'expectedexpected',
      verifier: 'verifierverifier',
      expiresAt: DateTime.utc(2026, 1, 1, 0, 5),
    );
    const callback = AuthCallback(
      grantId: 'dg_1234567890abcdef1234567890abcdef1234',
      state: 'differentdifferent',
    );

    expect(
      () => validateAuthCallback(pending, callback, DateTime.utc(2026, 1, 1)),
      throwsStateError,
    );
    expect(
      () => validateAuthCallback(
        pending,
        const AuthCallback(
          grantId: 'dg_1234567890abcdef1234567890abcdef1234',
          state: 'expectedexpected',
        ),
        DateTime.utc(2026, 1, 1, 0, 6),
      ),
      throwsStateError,
    );
  });

  test('builds web login URL for mobile scheme', () {
    final uri = buildWebLoginUri(
      state: 'state123456789012',
      challenge: 'challenge123456789012',
      webAppUrl: 'https://tantalum.example',
    );

    expect(uri.toString(), contains('/auth/mobile'));
    expect(uri.queryParameters['scheme'], 'tantalum-mobile');
    expect(uri.queryParameters['state'], 'state123456789012');
    expect(uri.queryParameters['challenge'], 'challenge123456789012');
  });
}
