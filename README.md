# SaferTaxi

[![iOS 17.0+](https://img.shields.io/badge/iOS-17.0%2B-blue.svg?style=flat&logo=apple)](https://developer.apple.com/ios/)
[![Swift 5.9](https://img.shields.io/badge/Swift-5.9-orange.svg?style=flat&logo=swift)](https://swift.org)
[![XcodeGen](https://img.shields.io/badge/Project-XcodeGen-lightgrey.svg?style=flat&logo=xcode)](https://github.com/yonaskolb/XcodeGen)
[![Tests](https://img.shields.io/badge/Tests-101%20Passed-brightgreen.svg?style=flat)](SaferTaxiTests/)
[![License](https://img.shields.io/badge/License-Proprietary-red.svg?style=flat)]()

**SaferTaxi** is an autonomous personal safety companion for iOS designed for taxi and rideshare passengers. Rather than relying solely on reactive panic buttons, SaferTaxi proactively monitors active trips in the background using dynamic route corridors, kinematic deviation detection, stationary anomaly tracking, and automated escalation protocols.

---

## Key Capabilities

### 1. Dynamic Route Corridor & Multi-Route Bundling
- **Multi-Route Awareness**: Fetches and evaluates primary and alternate directions via `MKDirections`, maintaining an approved route bundle rather than penalizing safe driver navigation choices.
- **Speed-Scaled Buffers**: Cross-track corridor boundaries dynamically expand between **500m** (city speeds $\le 45\text{ km/h}$) and **1,200m** (highway speeds $\ge 80\text{ km/h}$) to accommodate wider turning radiuses and highway interchanges.
- **Sinuosity Normalization**: Differentiates legitimate geographical road winding (e.g., harbor or mountain curves) from true off-route detours by comparing the ratio of actual driven path length to straight-line displacement.
- **Auto-Snap & History**: Automatically snaps the active corridor to approved alternate routes when drivers switch highways, preserving historical detour paths for situational audit trails.

### 2. Kinematic Deviation & Stationary Anomaly Detection
- **Unscheduled Stop Tracking**: Continuously monitors vehicle speeds on a 1Hz trip loop. If the vehicle drops below **5 km/h** for continuous **3 minutes** while farther than 40m from the destination, an unscheduled stop alert fires—even if device GPS updates idle while stationary.
- **Progressive Deviation Alerts**: When the vehicle leaves the safety corridor and continues moving away, a 45-second countdown timer initiates before auto-escalating.
- **Machine Learning Anomaly Detection**: Integrated with `RouteAnomalyDetectorV2` (`.mlpackage`) and `RideEfficiencyDetector` to evaluate trip progression against baseline speed and distance metrics.

### 3. Escalation & Emergency SOS Protocol
- **Wall-Clock Resynchronization**: Escalation grace countdowns anchor to absolute timestamps (`Date`), guaranteeing that backgrounding, device sleep, or app restarts cannot circumvent safety timers.
- **Deterrent Siren & Strobe**: Includes a high-decibel pulsing siren (`AVAudioPlayer`) and a high-frequency camera torch strobe (`AVCaptureDevice`) to disorient aggressors and alert bystanders.
- **Biometric Disarm Protection**: Optionally requires Face ID / Touch ID (`LocalAuthentication`) to disarm the SOS system or cancel escalation, preventing unauthorized dismissal if a passenger's phone is taken.
- **Tiered Notifications**: Dispatches persistent local alerts (`UNUserNotificationCenter`) at expiration, grace countdown, and final emergency stages.

### 4. Trip Sharing & Live ETA
- **Multi-Channel Dispatch**: Shares live trip progress and estimated arrival time via SMS (`MessageUI`) or standard iOS ShareSheet.
- **Universal Web Fallback**: Formats departure and ETA messages with both Apple Maps and Google Maps universal links so emergency contacts on any platform can track the trip.
- **One-Tap Arrival Confirmation**: Automatically triggers an arrival banner with a quick-send "I've Arrived Safely" broadcast once within 50m of the destination.

### 5. Live Activities & Dynamic Island
- **Real-Time Lock Screen Widget**: Powered by `ActivityKit` and `WidgetKit`, displaying remaining time, current ETA, distance off-route, and safety status (`.onRoute`, `.deviated`, `.unscheduledStop`, `.escalating`, `.sos`).
- **Dynamic Island Integration**: Compact leading/trailing glyphs and expanded presentation for continuous monitoring without keeping the app foregrounded.

### 6. MapKit Experience & Custom POI Interaction
- **Decoupled 60/120 FPS Rendering**: Map canvas separates high-frequency GPS heading ticks from parent view updates, eliminating layout thrash.
- **Native Apple Maps POI Tap**: Direct single-tap selection for Apple Maps Points of Interest (restaurants, transit stations, landmarks) and custom 32x32 glowing favorite tokens.
- **Arbitrary Spot Hold**: 350ms long-press gesture to drop a pin anywhere with reverse geocoding.

### 7. License Plate & Medallion Scanner
- **On-Device OCR**: Uses `VisionKit` camera capture and `VNRecognizeTextRequest` to scan taxi medallions and license plates.
- **Regional Schema Engine**: Validates extracted text against regional taxi and livery plate regular expression standards.

---

## Tech Stack & Architecture

| Layer | Technologies |
|---|---|
| **Platform** | iOS 17.0+ (iPhone) |
| **Language & Concurrency** | Swift 5.9+, Swift Concurrency (`async`/`await`, `@MainActor`) |
| **State Management** | Swift Observation framework (`@Observable`) |
| **Mapping & Navigation** | `MapKit`, `CoreLocation` (continuous background location tracking) |
| **Widgets & Lock Screen** | `ActivityKit`, `WidgetKit` |
| **Safety & Hardware** | `AVFoundation` (torch strobe, siren), `LocalAuthentication` (biometrics) |
| **Machine Learning & Vision** | `CoreML`, `Vision`, `VisionKit` (`DataScannerViewController`) |
| **Messaging & Notifications** | `MessageUI`, `UserNotifications` |
| **Build & Project Spec** | `XcodeGen` (`project.yml`) |

---

## Project Structure

```text
SaferTaxi/
├── project.yml                     # XcodeGen project specification
├── SaferTaxi/                      # Main iOS Application target
│   ├── Models/
│   │   ├── AppConstants.swift       # Global thresholds (speeds, timeouts, distances)
│   │   ├── AppSettings.swift        # User preferences & persistence
│   │   ├── FavoriteDestination.swift
│   │   ├── RecentDestination.swift
│   │   ├── EmergencyContact.swift
│   │   ├── TripState.swift          # Core state enum (.onboarding, .idle, .active, .escalation, .sos)
│   │   ├── SaferTaxiActivityAttributes.swift # Live Activity data contracts
│   │   └── RouteAnomalyDetectorV2.mlpackage  # Core ML route anomaly model
│   ├── Services/
│   │   ├── AppViewModel.swift       # Central orchestrator (@Observable)
│   │   ├── ViewModel/               # Domain-specific AppViewModel extensions
│   │   │   ├── AppViewModel+Routing.swift
│   │   │   ├── AppViewModel+SOS.swift
│   │   │   ├── AppViewModel+Timer.swift
│   │   │   ├── AppViewModel+Persistence.swift
│   │   │   └── AppViewModel+Testing.swift
│   │   ├── LocationManager.swift    # CoreLocation, corridor bounds & GPX simulation
│   │   ├── RouteDeviationDetector.swift # Cross-track math & sinuosity checks
│   │   ├── RideEfficiencyDetector.swift # Progress gating & detour checks
│   │   ├── LiveActivityManager.swift    # ActivityKit lifecycle
│   │   ├── NotificationManager.swift    # UNUserNotificationCenter delegate
│   │   ├── SecurityManager.swift        # Biometric authentication
│   │   ├── SirenManager.swift           # High-decibel alarm management
│   │   ├── StrobeManager.swift          # Camera torch strobing
│   │   ├── TripSharingManager.swift     # SMS & ShareSheet payloads
│   │   └── LicensePlateScannerService.swift # VisionKit OCR integration
│   └── Views/
│       ├── RootView.swift           # Top-level state-driven router
│       ├── Home/                    # Map, POI selection, search & favorites
│       │   ├── HomeMapView.swift
│       │   └── Components/HomeMapCanvasView.swift
│       ├── ActiveTrip/              # In-ride dashboard, drawer & settings
│       │   ├── ActiveDashboardView.swift
│       │   ├── TimeExtensionSheet.swift
│       │   └── SOSView.swift
│       ├── Escalation/              # Expired timer & grace period screen
│       │   └── EscalationView.swift
│       └── Onboarding/              # Permission requests & setup flow
├── SaferTaxiWidgets/                # Widget Extension target
│   ├── SaferTaxiLiveActivity.swift  # Dynamic Island & Lock Screen implementations
│   └── SaferTaxiWidgetBundle.swift
└── SaferTaxiTests/                  # Comprehensive unit test suite (101 tests)
    └── SaferTaxiTests.swift
```

---

## Getting Started

### Prerequisites
- macOS Sonoma or later
- Xcode 15.0 or later
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

### Setup & Generation
SaferTaxi uses XcodeGen to generate the `.xcodeproj` file cleanly from `project.yml`, ensuring no git merge conflicts in project files.

1. **Clone the repository**:
   ```bash
   git clone https://github.com/your-username/SaferTaxi.git
   cd SaferTaxi
   ```

2. **Generate the Xcode project**:
   ```bash
   xcodegen generate
   ```

3. **Open in Xcode**:
   ```bash
   open SaferTaxi.xcodeproj
   ```

---

## Testing & Verification

The repository includes a comprehensive unit test suite covering route deviation geometry, sinuosity normalization, stationary detection, timer synchronization, and security disarm flows.

### Running Unit Tests via CLI
```bash
xcodebuild test \
  -scheme SaferTaxi \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -only-testing:SaferTaxiTests
```

### Key Test Categories
- **Geometry & Kinematics**: Single-point polyline distance, cross-track corridor bounds, highway curve immunity vs straight highway detours.
- **Anomaly Detection**: Stationary timeout continuous tracking under stationary GPS, efficiency detector progress gating.
- **Fail-Safe Timer Resynchronization**: Wall-clock timestamp recovery transitioning from active $\to$ escalation $\to$ SOS after simulated device sleep.
- **Security & Authorization**: Face ID disarm requirements and emergency SMS payload verification.
- **Trip Sharing**: Departure, live ETA, and arrival confirmation formatting with Google Maps fallbacks.

---

## Simulation & Debugging Tools

The app includes built-in testing features for development without needing a moving vehicle:
- **GPX Trajectory Simulator**: Feed simulated GPX coordinates to test route following, off-route deviations, and tunnel GPS dropouts.
- **Simulation Speed Multiplier**: Accelerate safety timers ($1\times, 5\times, 10\times, 30\times$) in debug settings to verify escalation flows within seconds.
- **Manual Trigger Buttons**: Dedicated debug buttons in Settings for simulating malicious detours, unscheduled stops, and route recalculations.

---

## Privacy & Permissions

SaferTaxi requires the following system permissions to operate:
- **Location (`Always and When In Use`)**: Continuous background tracking to ensure passengers are monitored even when the phone is locked or in a bag.
- **Face ID (`NSFaceIDUsageDescription`)**: Prevents forced disarming of emergency SOS by unauthorized parties.
- **Camera (`NSCameraUsageDescription`)**: On-device optical character recognition for taxi license plate verification.
- **Notifications**: Critical push notifications for grace expiration and unscheduled stop check-ins.
