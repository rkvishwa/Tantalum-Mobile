import 'package:flutter_test/flutter_test.dart';
import 'package:tantalum_mobile/src/models.dart';
import 'package:tantalum_mobile/src/provisioning_logic.dart';

void main() {
  test('selects provisioning transport by board type', () {
    expect(
      provisioningModeForBoard(board('esp32:esp32:esp32s3')),
      ProvisioningMode.ble,
    );
    expect(
      provisioningModeForBoard(board('esp32:esp32:esp32c3')),
      ProvisioningMode.ble,
    );
    expect(
      provisioningModeForBoard(board('esp32:esp32:esp32s2')),
      ProvisioningMode.softAp,
    );
    expect(
      provisioningModeForBoard(board('esp8266:esp8266:nodemcuv2')),
      ProvisioningMode.softAp,
    );
  });

  test('validates WiFi credentials without persisting secrets', () {
    expect(validateWifiCredentials(ssid: '', password: ''), isNotNull);
    expect(validateWifiCredentials(ssid: 'Lab', password: ''), isNull);
    expect(validateWifiCredentials(ssid: 'Lab', password: '12345678'), isNull);
    expect(
      validateWifiCredentials(ssid: 'Lab', password: 'short'),
      contains('8-63'),
    );
    expect(
      validateWifiCredentials(ssid: 'Lab', password: 'validpass\n'),
      contains('printable ASCII'),
    );
  });

  test('derives board status from last seen freshness', () {
    final now = DateTime.utc(2026, 6, 16, 12);

    expect(
      effectiveBoardStatus(
        board(
          'esp32:esp32:esp32s3',
          status: 'online',
          lastSeen: now.subtract(const Duration(seconds: 60)).toIso8601String(),
        ),
        now: now,
      ),
      'online',
    );
    expect(
      effectiveBoardStatus(
        board(
          'esp32:esp32:esp32s3',
          status: 'online',
          lastSeen: now.subtract(const Duration(minutes: 10)).toIso8601String(),
        ),
        now: now,
      ),
      'offline',
    );
    expect(
      effectiveBoardStatus(board('esp32:esp32:esp32s3'), now: now),
      'pending',
    );
  });
}

Board board(
  String boardType, {
  String status = 'pending',
  String lastSeen = '',
}) {
  return Board(
    id: 'bd_1234567890',
    name: 'Board',
    boardType: boardType,
    status: status,
    runtimeVersion: '',
    provisioningStatus: '',
    lastSeen: lastSeen,
  );
}
