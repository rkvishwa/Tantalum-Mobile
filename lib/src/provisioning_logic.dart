import 'models.dart';

enum ProvisioningMode {
  ble('BLE'),
  softAp('SoftAP');

  const ProvisioningMode(this.label);

  final String label;

  String get apiValue => this == ProvisioningMode.ble ? 'ble' : 'softap';
}

const boardOnlineWindow = Duration(seconds: 150);
const boardClockSkewWindow = Duration(seconds: 30);

ProvisioningMode provisioningModeForBoard(Board board) {
  final type = board.boardType.toLowerCase();
  if (type.contains('esp32s2') ||
      type.contains('esp32-s2') ||
      type.contains('esp8266')) {
    return ProvisioningMode.softAp;
  }
  return ProvisioningMode.ble;
}

String effectiveBoardStatus(Board board, {DateTime? now}) {
  final rawStatus = board.status.trim().toLowerCase();
  if (rawStatus == 'disabled' ||
      rawStatus == 'blocked' ||
      rawStatus == 'revoked') {
    return rawStatus;
  }

  final lastSeen = DateTime.tryParse(board.lastSeen)?.toUtc();
  if (lastSeen == null) {
    return rawStatus == 'pending' ? 'pending' : 'offline';
  }

  final age = (now ?? DateTime.now()).toUtc().difference(lastSeen);
  if (age < -boardClockSkewWindow) {
    return 'offline';
  }

  return age <= boardOnlineWindow ? 'online' : 'offline';
}

Board? retainSelectedBoard(List<Board> boards, Board? selectedBoard) {
  if (boards.isEmpty) {
    return null;
  }
  if (selectedBoard == null) {
    return boards.first;
  }
  return boards.where((board) => board.id == selectedBoard.id).firstOrNull ??
      boards.first;
}

String? validateWifiCredentials({
  required String ssid,
  required String password,
}) {
  if (ssid.trim().isEmpty) {
    return 'Enter a WiFi name.';
  }
  if (password.isEmpty) {
    return null;
  }
  if (password.length < 8 || password.length > 63) {
    return 'WPA/WPA2 WiFi passwords must be 8-63 printable ASCII characters. Use an empty password only for open networks.';
  }
  if (!RegExp(r'^[\x20-\x7e]+$').hasMatch(password)) {
    return 'WPA/WPA2 WiFi passwords must use printable ASCII characters only.';
  }
  return null;
}

String cleanError(String message) {
  return message
      .replaceFirst(RegExp(r'^(Exception|StateError|FormatException):\s*'), '')
      .trim();
}
