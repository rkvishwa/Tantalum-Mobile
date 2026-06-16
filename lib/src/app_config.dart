class AppConfig {
  static const appName = 'Tantalum Mobile';
  static const endpoint = String.fromEnvironment(
    'APPWRITE_ENDPOINT',
    defaultValue: 'https://api.metl.run/v1',
  );
  static const projectId = String.fromEnvironment(
    'APPWRITE_PROJECT_ID',
    defaultValue: 'tantalum',
  );
  static const databaseId = String.fromEnvironment(
    'APPWRITE_DATABASE_ID',
    defaultValue: '697b8f660033fffde4be',
  );
  static const boardsCollectionId = String.fromEnvironment(
    'APPWRITE_BOARDS_COLLECTION_ID',
    defaultValue: 'boards',
  );
  static const boardAdminFunctionId = String.fromEnvironment(
    'APPWRITE_BOARD_ADMIN_FUNCTION_ID',
    defaultValue: 'board-admin',
  );
  static const authFunctionId = String.fromEnvironment(
    'APPWRITE_AUTH_FUNCTION_ID',
    defaultValue: 'desktop-auth',
  );
  static const webAppUrl = String.fromEnvironment(
    'TANTALUM_WEB_APP_URL',
    defaultValue: 'https://tantalum.knurdz.org',
  );
  static const callbackScheme = 'tantalum-mobile';
}
