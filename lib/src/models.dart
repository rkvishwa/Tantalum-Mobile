class UserSession {
  const UserSession({
    required this.id,
    required this.email,
    required this.name,
  });

  final String id;
  final String email;
  final String name;
}

class Board {
  const Board({
    required this.id,
    required this.name,
    required this.boardType,
    required this.status,
    required this.runtimeVersion,
    required this.provisioningStatus,
    required this.lastSeen,
  });

  final String id;
  final String name;
  final String boardType;
  final String status;
  final String runtimeVersion;
  final String provisioningStatus;
  final String lastSeen;

  factory Board.fromMap(Map<String, dynamic> data) {
    final id = '${data[r'$id'] ?? ''}';
    return Board(
      id: id,
      name: stringOrFallback(
        data['name'],
        id.isEmpty
            ? 'Board'
            : 'Board ${id.substring(id.length > 6 ? id.length - 6 : 0)}',
      ),
      boardType: stringOrFallback(data['boardType'], 'unknown'),
      status: stringOrFallback(data['status'], 'pending'),
      runtimeVersion: '${data['runtimeVersion'] ?? ''}',
      provisioningStatus: '${data['provisioningStatus'] ?? ''}',
      lastSeen: '${data['lastSeen'] ?? ''}',
    );
  }
}

class ProvisioningGrant {
  const ProvisioningGrant({required this.serviceName, required this.pop});

  final String serviceName;
  final String pop;
}

String stringOrFallback(Object? value, String fallback) {
  final text = '$value'.trim();
  return text.isEmpty || text == 'null' ? fallback : text;
}
