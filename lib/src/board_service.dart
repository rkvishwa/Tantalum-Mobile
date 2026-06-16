import 'dart:convert';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/enums.dart';

import 'app_config.dart';
import 'models.dart';
import 'provisioning_logic.dart';

const boardSelectFields = [
  r'$id',
  'name',
  'boardType',
  'status',
  'runtimeVersion',
  'provisioningStatus',
  'lastSeen',
  'createdAt',
];

class BoardService {
  BoardService(Client client)
    : databases = Databases(client),
      functions = Functions(client);

  final Databases databases;
  final Functions functions;

  Future<List<Board>> listBoards() async {
    final response = await databases.listDocuments(
      databaseId: AppConfig.databaseId,
      collectionId: AppConfig.boardsCollectionId,
      queries: [
        Query.select(boardSelectFields),
        Query.orderDesc('createdAt'),
        Query.limit(100),
      ],
    );
    return response.documents
        .map((document) => Board.fromMap(document.data))
        .toList(growable: false);
  }

  Future<ProvisioningGrant> requestProvisioning(
    Board board,
    ProvisioningMode mode,
  ) async {
    final execution = await functions.createExecution(
      functionId: AppConfig.boardAdminFunctionId,
      body: jsonEncode({'boardId': board.id, 'mode': mode.apiValue}),
      xasync: false,
      path: '/start-provisioning',
      method: ExecutionMethod.pOST,
      headers: {'content-type': 'application/json'},
    );

    final parsed = _parseExecution(execution);
    final provisioning = parsed['provisioning'];
    if (provisioning is! Map) {
      throw StateError(
        'Provisioning details were missing from the cloud response.',
      );
    }
    final serviceName =
        '${provisioning['serviceName'] ?? fallbackServiceName(board.id)}';
    final pop = '${provisioning['pop'] ?? ''}';
    if (serviceName.trim().isEmpty) {
      throw StateError('Provisioning service name was empty.');
    }
    return ProvisioningGrant(serviceName: serviceName, pop: pop);
  }
}

String fallbackServiceName(String boardId) {
  final suffix = boardId.length > 8
      ? boardId.substring(boardId.length - 8)
      : boardId;
  return 'Tantalum-$suffix';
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
