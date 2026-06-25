# Architecture Overview

Tantalum Mobile is built using Flutter, targeting Android 8.0 and above. Its primary goal is to securely provision WiFi credentials to Tantalum cloud boards without leaking sensitive network data to the cloud.

## System Components

### 1. Presentation Layer
- Standard Flutter widgets relying on Material Design.
- Separated from business logic using provider-like patterns (or standalone logic classes).

### 2. Business Logic Layer
Located in `lib/src/`:
- **`auth_logic.dart` & `auth_service.dart`**: Handles OAuth integration with the Appwrite backend via deep links (`tantalum-mobile://auth/callback`). Manages secure token storage.
- **`provisioning_logic.dart` & `provisioning_bridge.dart`**: Interfaces with the underlying Android native code. This is where Flutter delegates to Espressif's Android SDK to execute BLE/SoftAP provisioning.
- **`board_service.dart`**: Communicates with Appwrite to list boards and request provisioning windows from the `board-admin` cloud function.

### 3. Native Android Bridge
- **`com.tantalum.mobile/provisioning` Method Channel**: Because the Espressif provisioning library (`com.github.espressif:esp-idf-provisioning-android:lib-2.4.4`) is native to Android, the Flutter app uses a MethodChannel to pass connection commands (Start BLE scan, connect to SoftAP, send credentials) down to the native layer.

### 4. Data Layer
- **Appwrite SDK**: Used for all cloud interactions (Authentication, Database lookups for `boards`, and executing functions).
- **`flutter_secure_storage`**: Securely stores the active session tokens on the device so the user does not have to constantly re-authenticate.

## Provisioning Data Flow

The lifecycle of a provisioning event works as follows:

1. **Authentication**: The user signs in via the Tantalum Web App. The app receives a session token via an App Link callback.
2. **Board Selection**: `board_service.dart` fetches the list of the user's registered boards from the Appwrite `boards` collection.
3. **Provisioning Request**: The user selects a board. The app calls the Appwrite `board-admin` function to open a temporary provisioning window for that specific board.
4. **Local Hardware Handshake**: The app connects to the ESP32 board directly via BLE or SoftAP using Espressif's protocol over the MethodChannel.
5. **Credential Transfer**: The user inputs their local WiFi SSID and password. These are transmitted *directly* to the board over the local connection.
6. **Completion**: The board connects to the local WiFi and authenticates itself to the Tantalum Cloud. The mobile app closes the connection and discards the credentials.

## Security Guarantees
Because of this architecture, **WiFi credentials never touch the Tantalum Cloud.** They remain strictly between the user's mobile device and the ESP32 board.
