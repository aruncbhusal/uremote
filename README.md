# U-Remote

![U-Remote logo](assets/branding/uremote-logo-s.png)

**An Android infrared remote-control application built with Flutter.**

![Platform: Android](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)
![Framework: Flutter](https://img.shields.io/badge/Framework-Flutter-02569B?logo=flutter&logoColor=white)
![Language: Dart](https://img.shields.io/badge/Language-Dart-0175C2?logo=dart&logoColor=white)
![IR Protocols: 14](https://img.shields.io/badge/IR%20Protocols-14-informational)
![Device Profiles: 40](https://img.shields.io/badge/Device%20Profiles-40-informational)

U-Remote is an Android application that uses a phone's built-in infrared (IR) emitter to control supported televisions, projectors, and air conditioners. It combines a local collection of IR command profiles with protocol-specific signal encoding and native Android hardware integration.

Originally developed as an individual academic project for the Mobile Phone Reuse Project competition at the Department of Electronics and Computer Engineering, Pulchowk Campus, the application was subsequently redeveloped to implement the IR transmission pipeline, improve its architecture, and introduce automated verification.

> **Hardware requirement:** IR transmission requires an Android device with a compatible built-in IR emitter. The application does not turn a phone without IR hardware into an infrared remote.

## Screenshots

| Home | Device selection | Remote control |
|:---:|:---:|:---:|
| ![Home screen](docs/screenshots/home.png) | ![Device selection](docs/screenshots/device-selection.png) | ![Remote control](docs/screenshots/remote-control.png) |

| Favorites | IR diagnostics |
|:---:|:---:|
| ![Favorites](docs/screenshots/favorites.png) | ![IR diagnostics](docs/screenshots/ir-diagnostics.png) |

*Screenshots show the application interface. Actual IR transmission requires compatible hardware.*

## Features

- **Device profiles:** Browse supported televisions, projectors, and air conditioners by category and brand.
- **IR command transmission:** Convert device commands into timed infrared signals and transmit them through Android's IR hardware interface.
- **Protocol encoding:** Generate signals for 14 supported IR protocol identifiers.
- **Hardware capability detection:** Check for an available IR service, emitter, and supported carrier-frequency ranges.
- **Persistent favorites:** Save and manage favorite device profiles across application restarts.
- **IR diagnostics:** Inspect hardware availability and exercise the command-transmission pipeline.
- **Command serialization:** Serialize transmissions sharing the same device and protocol state to prevent toggle-state inconsistencies.

## Supported devices and protocols

The application currently includes **40 device profiles** sourced from the community-maintained Infrared Remote Control Database (IRDB).

| Category         | Profiles |
| ---------------- | -------: |
| Televisions      |       25 |
| Projectors       |       12 |
| Air conditioners |        3 |
| **Total**        |   **40** |

Supported protocol identifiers:

`NEC`, `NEC1`, `SAMSUNG20`, `SONY12`, `SONY15`, `JVC`, `PANASONIC`, `SAMSUNG`, `APPLE`, `AIWA`, `RCA`, `RC5`, `RC6`, `SHARP`.

The application parses the IRDB CSV profiles using their column headers, validates command data, and converts supported commands into timed IR signal patterns.

The presence of a profile or protocol in the application does not guarantee compatibility with every device from that manufacturer. IR command mappings are dependent on the underlying profile data and the target appliance's implementation.

## Architecture

The application separates the presentation layer, device data access, command mapping, signal encoding, and hardware communication.

![U-Remote application architecture diagram](docs/architecture/uremote-architecture.jpeg)

### IR transmission pipeline

1. The user selects a device profile and invokes a remote-control action.
2. `RemoteCommandMapper` resolves the semantic action to a command name in the selected profile.
3. `DeviceRepository` loads and parses the corresponding IRDB CSV profile and retrieves the matching command.
4. `IrCommandSender` coordinates signal generation and transmission.
5. `IrProtocolEncoder` converts the command parameters into a timed signal pattern and carrier frequency.
6. `IrTransmitter` validates the signal and checks hardware capabilities.
7. A Flutter `MethodChannel` passes the signal to the native Android implementation.
8. Android uses its consumer infrared hardware interface to transmit the signal.

For RC5 and RC6, toggle state is committed only after successful transmission. Commands sharing the same device and protocol state are serialized to avoid concurrent updates to that state.

### Project structure

```text
lib/
├── main.dart
├── app_state.dart
├── models/
│   ├── device_profile.dart
│   ├── ir_command.dart
│   └── ir_signal.dart
├── repositories/
│   └── device_repository.dart
├── screens/
│   ├── home_screen.dart
│   ├── device_selection_screens.dart
│   ├── remote_control_screens.dart
│   └── ir_diagnostics_screen.dart
└── services/
    ├── favorite_device_manager.dart
    ├── ir_command_sender.dart
    ├── ir_diagnostic_service.dart
    ├── ir_hardware_service.dart
    ├── ir_protocol_encoder.dart
    ├── ir_transmitter.dart
    └── remote_command_mapper.dart

assets/
└── irdb/
    ├── index.json
    ├── TV/
    ├── Projector/
    └── Air Conditioner/

android/
└── app/
    └── src/
        └── main/
            └── kotlin/
                └── np/
                    └── com/
                        └── acb/
                            └── uremote/
                                └── MainActivity.kt

test/
```

## Technology stack

| Component                     | Technology              |
| ----------------------------- | ----------------------- |
| Cross-platform UI framework   | Flutter                 |
| Application language          | Dart                    |
| Native Android integration    | Kotlin                  |
| IR hardware interface         | Android Consumer IR API |
| Flutter–Android communication | MethodChannel           |
| Device profile storage        | CSV and JSON assets     |
| Favorites persistence         | `shared_preferences`    |
| CSV parsing                   | `csv` package           |
| Automated verification        | Flutter Test            |
| Static analysis               | Dart / Flutter Analyzer |

## Verification and testing

The project includes automated tests covering command parsing, protocol encoding, signal validity, hardware interaction boundaries, and application behavior.

The current test suite contains **92 passing tests**, including protocol golden-vector tests and regression checks for corrected IRDB command mappings.

The repository also uses GitHub Actions for automated Flutter checks.

Local verification commands:

```bash
dart format lib test
flutter analyze
flutter test
flutter build apk --debug
git diff --check
```

The tests validate software behavior, including the generation of valid signal patterns across all 40 device profiles. They do not establish that every profile has been verified against its physical appliance.

## Limitations

- **Hardware dependency:** IR transmission requires a compatible Android device with an integrated IR emitter and supported carrier frequencies.
- **Physical interoperability:** The implementation has not been independently validated against physical appliances. Actual compatibility may vary by device and profile.
- **Profile coverage:** The current database contains 40 profiles. It is not an exhaustive database of all manufacturers or appliance models.
- **Repeat behavior:** Certain protocol-specific held-key repeat sequences are not implemented, including NEC1 hold repeats, Aiwa ditto repeats, JVC headerless repeats, and RC5/RC6 held-key repeat sequences. Sony SIRC currently emits three complete frames per command.
- **No IR learning:** The application does not currently capture or learn signals from existing physical remotes.
- **No custom layouts:** Arbitrary remote-button layouts and user-defined IR command profiles are not currently supported.

## Getting started

### Prerequisites

- Flutter SDK
- Dart SDK compatible with the project's Flutter version
- Android Studio or an Android SDK installation
- An Android device or emulator for running the application
- A physical Android device with a compatible IR emitter for actual transmission

### Clone the repository

```bash
git clone https://github.com/aruncbhusal/uremote.git
cd uremote
```

### Install dependencies

```bash
flutter pub get
```

### Run the application

```bash
flutter run
```

### Build a debug APK

```bash
flutter build apk --debug
```

The generated APK is located at:

```text
build/app/outputs/flutter-apk/app-debug.apk
```

## Data source and attribution

Device command profiles are based on the community-maintained [Infrared Remote Control Database (IRDB)](https://github.com/probonopd/irdb).

IRDB provides the source command data used by the application. The application includes profile indexing, parsing, validation, protocol encoding, and transmission functionality around that data.

Please refer to the upstream repository for its licensing and attribution requirements.

## Project background

U-Remote was initially developed in July 2024 as an individual academic project for the Mobile Phone Reuse Project competition organized by the Department of Electronics and Computer Engineering, Pulchowk Campus.

The original implementation focused on the Flutter interface and device-selection experience. Subsequent independent redevelopment introduced the command-processing pipeline, protocol encoders, Android IR hardware integration, persistent favorites, diagnostics, modular architecture, and automated tests.

**Developer:** Arun Chandra Bhusal

**Repository:** [github.com/aruncbhusal/uremote](https://github.com/aruncbhusal/uremote)

**Developer profile:** [github.com/aruncbhusal](https://github.com/aruncbhusal)