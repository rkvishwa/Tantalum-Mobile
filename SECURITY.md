# Security Policy

Security is a core design principle of the Tantalum project. Because Tantalum Mobile interacts directly with local networks and hardware devices, we take vulnerability reports very seriously.

## Supported Versions

Currently, only the latest active release of Tantalum Mobile receives security updates. If you are using a self-compiled or forked version, please ensure you pull the latest changes from the `main` branch regularly.

| Version | Supported          |
| ------- | ------------------ |
| >= 1.0  | :white_check_mark: |
| < 1.0   | :x:                |

## Reporting a Vulnerability

If you discover a security vulnerability within Tantalum Mobile, please **do not** open a public issue. 

Instead, send an email to our security team at **[hello@knurdz.org](mailto:hello@knurdz.org)**.

We will acknowledge your report within 48 hours, and we will keep you updated on our progress towards a fix. Once the issue is resolved, we will publish a security advisory and credit you for the discovery (if desired).

## Our Security Architecture

When auditing the app, please keep in mind the following design constraints and features:

1. **Local Credential Transfer**: WiFi credentials (SSID and Password) must only be sent over local, direct connections (BLE or SoftAP) using Espressif's encrypted provisioning protocols.
2. **No Cloud Uploads**: The app is strictly forbidden from uploading WiFi credentials to any external server, including the Tantalum Appwrite instance.
3. **No Persistent Storage**: WiFi credentials are not stored persistently on the mobile device. They are kept in memory only for the duration of the provisioning transaction.
4. **Secure Token Storage**: Authentication tokens retrieved from Appwrite are stored securely utilizing the native Android Keystore (via `flutter_secure_storage`).

If you find that the app violates any of these principles, please report it immediately as a critical vulnerability.
