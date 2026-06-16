# Tantalum Mobile

Android companion app for Tantalum cloud-board WiFi provisioning.

The desktop IDE still flashes the cloud runtime over USB. This app signs in through the Tantalum web app, lists the signed-in user's boards, requests a short provisioning window through `board-admin`, and sends WiFi credentials directly to the board over Espressif BLE or SoftAP. WiFi credentials are not uploaded to Tantalum Cloud and are not stored by the app.

## Run

```bash
flutter pub get
flutter run \
  --dart-define=APPWRITE_ENDPOINT=https://api.metl.run/v1 \
  --dart-define=APPWRITE_PROJECT_ID=tantalum \
  --dart-define=APPWRITE_DATABASE_ID=697b8f660033fffde4be \
  --dart-define=APPWRITE_BOARDS_COLLECTION_ID=boards \
  --dart-define=APPWRITE_BOARD_ADMIN_FUNCTION_ID=board-admin \
  --dart-define=APPWRITE_AUTH_FUNCTION_ID=desktop-auth \
  --dart-define=TANTALUM_WEB_APP_URL=https://tantalum.knurdz.org
```

## Android

- Package: `com.tantalum.mobile`
- Callback: `tantalum-mobile://auth/callback`
- Minimum SDK: Android 8.0 / API 26
- Native bridge: `com.tantalum.mobile/provisioning`
- Espressif dependency: `com.github.espressif:esp-idf-provisioning-android:lib-2.4.4`

Register the Appwrite platform once:

```bash
appwrite projects create-platform \
  --project-id tantalum \
  --type flutter-android \
  --name "Tantalum Mobile" \
  --key com.tantalum.mobile
```
