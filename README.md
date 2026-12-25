# 🥊 AirBrawl

**Superpowers in Your Pocket — A Motion-Controlled Fighting Game**

AirBrawl is a 2D fighting game that transforms your smartphone into a motion-based game controller. Players use real-world movements, gestures, and voice input to control their fighters and perform attacks.

## 🎮 Project Overview

AirBrawl combines mobile sensors, voice interaction, and real-time gameplay to create an interactive fighting experience.

### Key Features

- **Gyroscope Controls:** Tilt your phone to move your fighter.
- **Accelerometer Controls:** Use quick phone movements to trigger punches.
- **Voice-Powered Super Move:** Charge and unleash a special attack using your voice.
- **Combat System:** Punches, hooks, uppercuts, blocking, and special attacks.
- **Practice Mode:** Improve your fighting skills.
- **Match System:** Compete in fighting rounds and view match results.
- **Leaderboard:** Track player performance and match history.

## 🛠️ Technology Stack

| Component | Technology |
|---|---|
| Frontend | Flutter |
| Game Engine | Flame |
| Backend | Serverpod |
| Database | PostgreSQL |
| State Management | Riverpod |
| Motion Sensors | sensors_plus |
| Audio | audioplayers |
| Voice Input | Microphone / Audio Recording |

## 🏗️ Project Structure

```text
AirBrawl/
├── airbrawl_flutter/   # Flutter game application
├── airbrawl_server/    # Serverpod backend
├── airbrawl_client/    # Generated Serverpod client
├── README.md
└── pubspec.yaml
```

## 🚀 Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- Docker Desktop
- Serverpod CLI
- Android SDK (for Android development)

### Setup

1. Clone the repository:

```bash
git clone https://github.com/Swapnilbhabal/AirBrawl.git
cd AirBrawl
```

2. Install dependencies:

```bash
dart pub get
```

3. Start the required backend services using Docker Compose.

4. Run the Serverpod backend using your local development configuration.

5. Run the Flutter application:

```bash
cd airbrawl_flutter
flutter run
```

**Note:** Configure your local backend and environment credentials before running the application. Never commit production credentials or API tokens.

## 🌐 Live Deployment

- **Game:** https://airbrawl.serverpod.space/
- **Repository:** https://github.com/Swapnilbhabal/AirBrawl

## 👥 Team

**Team Name:** sudoroot

## 📌 Project Status

Developed as part of the LightHouse × Serverpod Hackathon.

---

*AirBrawl — Move. Fight. Conquer.*
