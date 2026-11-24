# 🛰️ Offline Location GPS — Hybrid GNSS & Geodetic Positioning Engine

> **High-precision, autonomous Android location finder that determines your exact physical position, human-readable town/city names, and geodetic coordinates anywhere on Earth — with or without internet, cellular signals, or Wi-Fi.**

[![Flutter](https://img.shields.io/badge/Flutter-3.50.0-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.14.0-0175C2?logo=dart)](https://dart.dev)
[![Android](https://img.shields.io/badge/Android-5.0_to_15+-3DDC84?logo=android)](https://developer.android.com)
[![Offline](https://img.shields.io/badge/Offline-100%25_Autonomous-00E5FF)](https://github.com)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

---

## 📌 Overview

**Offline Location GPS** is an engineering-grade navigation tool built with Flutter for Android. It operates as an **autonomous hybrid system**:
- **When Online (📶)**: Connects to high-speed reverse-geocoding engines (BigDataCloud & OpenStreetMap) to provide real-time street, road, village, mandal, district, and live vector map tiles.
- **When 100% Offline (📴)**: Disconnects from all networks and determines position purely from direct **microwave radio waves (1575.42 MHz)** transmitted by orbital satellites at 20,200 km altitude, resolving human-readable place names via an on-device mathematical spatial database.

---

## 🌐 Hybrid Dual-Engine Architecture

```
                                 ┌─────────────────────────────────┐
                                 │    INTERNAL SENSORS & GNSS      │
                                 └────────────────┬────────────────┘
                                                  │
                         ┌────────────────────────┴────────────────────────┐
                         │                                                 │
                📶 NETWORK AVAILABLE                             📴 ZERO SIGNAL / OFFLINE
                         │                                                 │
            🟢 [ONLINE LIVE MODE]                             🔵 [OFFLINE GNSS MODE]
      • Exact Street / Road / Village                   • Raw Microwave Satellite Signals
      • Fast 150ms BigDataCloud Geocoder                • Speed-of-Light Flight Time: d = c·Δt
      • OpenStreetMap vector tile streaming             • 4-Sphere 3D Orbital Trilateration
      • Dynamic zoom and road discovery                 • Built-in Offline Spatial Boundary Database
                                                        • Offline Tile Cache & Tactical Radar Grid
```

---

## 🔬 Mathematical & Physics Principles Applied

### 1. Speed-of-Light Time-of-Flight ($d = c \cdot \Delta t$)
Orbiting atomic clocks transmit signals with exact timestamps ($T_{tx}$). The phone's receiver records reception time ($T_{rx}$). Distance to each satellite is:
$$\rho_i = c \cdot (T_{rx} - T_{tx})$$
*(where $c = 299,792,458 \text{ m/s}$ is the speed of light)*.

### 2. Four-Sphere 3D Trilateration
Three satellites create overlapping spheres in space that intersect at two points. A fourth satellite resolves receiver clock bias ($\Delta t$) and eliminates the false intersection, pinpointing exact 3D coordinates $(X, Y, Z)$:
$$\sqrt{(x - x_i)^2 + (y - y_i)^2 + (z - z_i)^2} + c \cdot \Delta t = \rho_i$$

### 3. WGS-84 Geodetic Projections
Calculates multiple navigation formats on-device with zero network:
* **Decimal Degrees (DD)**: High-resolution coordinates (e.g. `14.68190° N, 77.60060° E`).
* **Degrees Minutes Seconds (DMS)**: Navigational format (`14° 40' 54.8" N, 77° 36' 2.2" E`).
* **Universal Transverse Mercator (UTM)**: Flat Earth metric projection with 60 longitudinal zones and metric Easting/Northing for military and topographical paper maps.
* **Open Location Code (Plus Code)**: Base-20 spatial grid hash (e.g. `7J6VMJJ2+Q6`) for sharing location via voice radio or SMS.
* **Solar Ephemeris & Azimuth**: Computes real-time solar elevation and sun bearing for celestial orientation.

### 4. Great-Circle Spherical Trigonometry (Haversine Formula)
Used by the built-in offline geocoder to calculate distances between your position and hundreds of curated district and town centers:
$$a = \sin^2\left(\frac{\Delta \phi}{2}\right) + \cos(\phi_1)\cos(\phi_2)\sin^2\left(\frac{\Delta \lambda}{2}\right)$$
$$d = 2R \cdot \text{atan2}\left(\sqrt{a}, \sqrt{1-a}\right)$$

---

## ✨ Key Features

* **100% Offline Capability**: Runs in Airplane Mode without SIM, mobile data, or Wi-Fi.
* **Zero Fake / Stale Locations**: Rejects stale cached positions and forces a live high-accuracy satellite fix.
* **Instant Town & District Resolution**:
  - *Online*: Street, road, neighborhood, village, mandal, district, state.
  - *Offline*: Resolves nearest town, district, and state using on-device spatial database.
* **Interactive Map**:
  - Streams OpenStreetMap when connected.
  - Loads locally cached tiles when offline (download 5 km or 15 km packs).
  - Displays a high-tech tactical coordinate radar grid if zero tiles are downloaded.
* **Live Satellite Constellation Radar**: Visualizes overhead positions and Signal-to-Noise Ratio (SNR) for GPS (USA), GLONASS (Russia), Galileo (Europe), and BeiDou (China).
* **One-Tap Location Sharing**: Copy full geodetic report (coordinates, place name, altitude, speed, bearing, accuracy) to clipboard.
* **One-Tap GPS Refresh**: Instantly re-queries sensors and satellites on demand.

---

## 📱 Installation & Setup

### Download Pre-built Release APK
The compiled, cryptographically signed release APK is available in the repository root:
* **Path**: [`app-release.apk`](app-release.apk)
* **Signature**: Cryptographic V2 + V3 signed (Target SDK 34, Min SDK 21).

### Build from Source

```bash
# 1. Clone repository
git clone https://github.com/your-username/offline-location-gps.git
cd offline-location-gps

# 2. Fetch Flutter packages
flutter pub get

# 3. Run unit tests
flutter test

# 4. Build signed production APK
flutter build apk --release
```

Output APK will be located at:
```
build/app/outputs/flutter-apk/app-release.apk
```

---

## 🧪 Testing in Airplane Mode

1. Turn on **Airplane Mode** on your phone (turn off Wi-Fi and Mobile Data).
2. Ensure device **Location (GPS)** is turned **ON**.
3. Open **Offline Location GPS** and step near a **window, balcony, or outdoors**.
4. The status badge will display 🔵 **`100% OFFLINE • SATELLITE GNSS`**, lock onto orbital satellites, and display your exact coordinates, town name, and mathematical projections.

---

## 📄 License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.
