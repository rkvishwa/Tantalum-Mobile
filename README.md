<div align="center">

# Tantalum Mobile

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/licenses/MIT)
[![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?logo=flutter&logoColor=white)](#)
[![Android](https://img.shields.io/badge/Android-%233DDC84.svg?logo=android&logoColor=white)](#)
[![Appwrite](https://img.shields.io/badge/Appwrite-%23FD366E.svg?logo=appwrite&logoColor=white)](#)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](CONTRIBUTING.md)

**Android companion app for Tantalum cloud-board WiFi provisioning.**

</div>

## Overview

Tantalum Mobile is a companion Flutter application for the Tantalum ecosystem. While the Tantalum Desktop IDE flashes the cloud runtime over USB, this mobile app bridges the gap for field deployments by handling secure WiFi provisioning via Espressif BLE or SoftAP.

By authenticating through the Tantalum web app, users can view their registered boards, request a temporary provisioning window through `board-admin`, and seamlessly send local WiFi credentials to the board. 

> [!IMPORTANT]
> **Privacy First**: WiFi credentials are sent directly to the board over a local connection. They are **never** uploaded to Tantalum Cloud and are **never** stored by the application.

### Screenshots

<div align="center">
  <img src="./images/1.jpeg" width="30%" alt="Tantalum Mobile Screenshot 1" />
  &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;
  <img src="./images/2.jpeg" width="30%" alt="Tantalum Mobile Screenshot 2" />
</div>

## 🌐 The Tantalum Ecosystem

Tantalum is composed of three interconnected open-source projects that work together to provide a complete hardware development and deployment platform:

1. **[Tantalum IDE](https://github.com/rkvishwa/Tantalum-IDE)**: The core desktop application. It provides the code editor, local workspace management, firmware compilation (via Arduino CLI), OTA deployment orchestration, and the Agentic AI coding assistant.
2. **[Tantalum Web](https://github.com/rkvishwa/Tantalum-Web)**: The cloud portal and admin dashboard. It handles user authentication, cloud board management, firmware version tracking, AI agent settings, and administrative oversight.
3. **[Tantalum Mobile](https://github.com/rkvishwa/Tantalum-Mobile)**: The companion Android app. Used for securely provisioning WiFi credentials to IoT boards in the field via BLE or SoftAP, bridging physical hardware to your cloud account without exposing credentials.

---

## ✨ Features

- **OAuth Authentication**: Secure sign-in flow via the Tantalum Web App and Appwrite.
- **Board Management**: View all registered boards associated with your user account.
- **Direct Provisioning**: Uses Espressif's native provisioning tools to send WiFi credentials directly to ESP32 boards via BLE or SoftAP.
- **Secure Cloud Bridge**: Requests temporary provisioning tokens from Tantalum Cloud without ever exposing sensitive WiFi details to the cloud.
- **Modern Flutter UI**: Material Design interface optimized for Android 8.0+.

## 🚀 Getting Started

### Prerequisites

- Flutter SDK (`^3.11.0`)
- Android Studio / Android SDK (Minimum SDK: Android 8.0 / API 26)
- Access to a Tantalum Appwrite instance.

### Installation

1. Clone the repository and navigate to the project directory:
   ```bash
   git clone https://github.com/knurdz/tantalum-mobile.git
   cd tantalum-mobile
   ```

2. Fetch Flutter dependencies:
   ```bash
   flutter pub get
   ```

3. Run the application with your environment variables:
   ```bash
   flutter run \
     --dart-define=APPWRITE_ENDPOINT=https://api.metl.run/v1 \
     --dart-define=APPWRITE_PROJECT_ID=tantalum \
     --dart-define=APPWRITE_DATABASE_ID=697b8f660033fffde4be \
     --dart-define=APPWRITE_BOARDS_COLLECTION_ID=boards \
     --dart-define=APPWRITE_BOARD_ADMIN_FUNCTION_ID=board-admin \
     --dart-define=APPWRITE_AUTH_FUNCTION_ID=desktop-auth \
     --dart-define=TANTALUM_WEB_APP_URL=https://tantalum.knurdz.org
   ```

## 🛠️ Self-Hosting Guide

If you are running your own Tantalum Cloud (Appwrite instance), you need to configure your Appwrite project to accept connections from your mobile build.

### 1. Register the Android Platform

Register the Flutter Android platform on your Appwrite instance:

```bash
appwrite projects create-platform \
  --project-id tantalum \
  --type flutter-android \
  --name "Tantalum Mobile" \
  --key com.tantalum.mobile
```

### 2. App Config Details

Ensure your built app matches these parameters:
- **Package Name**: `com.tantalum.mobile`
- **Auth Callback Scheme**: `tantalum-mobile://auth/callback`
- **Native Bridge**: `com.tantalum.mobile/provisioning`
- **Espressif Dependency**: `com.github.espressif:esp-idf-provisioning-android:lib-2.4.4`

If you change the package name in `pubspec.yaml` or Android configurations, make sure to update the Appwrite platform `--key` to match.

## 📚 Documentation

For more in-depth information about the project's internal design, security model, and how to contribute, refer to our extended documentation:

- [Architecture Overview](ARCHITECTURE.md)
- [Contributing Guidelines](CONTRIBUTING.md)
- [Security Policy](SECURITY.md)

## 📄 License

This project is licensed under the **MIT License**. See the [LICENSE](LICENSE) file for more details.
