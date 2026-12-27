# 🥊 AirBrawl

### Superpowers in Your Pocket — A Motion-Controlled Fighting Game

**AirBrawl** is a 2D motion-controlled fighting game that transforms your smartphone into an interactive game controller. Instead of relying entirely on traditional buttons, players use real-world movements, gestures, and voice input to control their fighters, perform attacks, defend themselves, and unleash powerful special moves.

Built using **Flutter, Flame, and Serverpod**, AirBrawl combines mobile sensor technology, voice interaction, and game development to create a more immersive and interactive fighting experience.

---

## 🎮 Project Overview

AirBrawl explores a new way of interacting with fighting games by using the smartphone's built-in hardware as the primary input mechanism.

Players can use their phone's motion sensors to execute different fighting actions and microphone input to power special attacks. The game combines these physical interactions with a 2D fighting environment, combat mechanics, and backend-supported gameplay features.

## ✨ Key Features

- **Gyroscope Controls:** Use phone orientation and tilting gestures to control fighter movement.
- **Accelerometer Controls:** Detect quick phone movements to trigger punches and other combat actions.
- **Voice-Powered Super Move:** Use microphone input to charge and unleash a powerful special attack called **ROAR BLAST**.
- **Combat System:** Perform punches, hooks, uppercuts, blocking, and special attacks.
- **Practice Mode:** Improve fighting skills and become familiar with the motion-based controls.
- **Match System:** Participate in fighting rounds and view match results.
- **Leaderboard:** Track player performance and match history.
- **Interactive Gameplay:** Connect real-world physical movements with in-game actions.

## 🛠️ Technology Stack

| Component | Technology |
|---|---|
| Frontend | Flutter |
| Programming Language | Dart |
| Game Engine | Flame |
| Backend | Serverpod 4 |
| Database | PostgreSQL |
| State Management | Riverpod |
| Motion Sensors | sensors_plus |
| Audio / Voice Input | Microphone input and audio processing |
| Version Control | Git and GitHub |

## 🏗️ Project Architecture

AirBrawl follows a modular three-package architecture using Serverpod.

```text
AirBrawl/
│
├── airbrawl_flutter/       # Flutter game application
│   ├── lib/
│   ├── assets/
│   ├── android/
│   └── web/
│
├── airbrawl_server/        # Serverpod backend
│   ├── lib/
│   ├── config/
│   ├── migrations/
│   └── test/
│
├── airbrawl_client/        # Generated Serverpod client
│   └── lib/
│
├── docs/                   # Project documentation
├── tools/                  # Development utilities
│
├── README.md
└── pubspec.yaml
```

### Application Flow

```text
Smartphone Sensors
       |
       v
Flutter Application
       |
       v
Game Engine (Flame)
       |
       v
Serverpod Client
       |
       v
Serverpod Backend
       |
       v
PostgreSQL Database
```

The Flutter application handles the user interface, sensor interactions, and gameplay. Flame powers the 2D game experience, while Serverpod provides backend functionality and database integration.

## 🚀 Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- Android Studio or another compatible development environment
- Android SDK for Android development
- Git
- Docker Desktop for local backend services
- Serverpod CLI compatible with the project version

### Installation

**1. Clone the repository**

```bash
git clone https://github.com/Swapnilbhabal/AirBrawl.git
```

**2. Navigate to the project directory**

```bash
cd AirBrawl
```

**3. Install Flutter dependencies**

```bash
cd airbrawl_flutter
flutter pub get
```

**4. Configure and start the backend**

Use the existing Serverpod configuration and Docker Compose setup to start the required local backend services.

Ensure local environment credentials are configured before starting the backend.

**5. Run the Flutter application**

```bash
flutter run
```

For sensor-based gameplay, testing on a physical Android device is recommended because emulators may not accurately reproduce real sensor behaviour.

## 🔐 Configuration and Security

- Keep `config/passwords.yaml` out of version control.
- Store local database credentials in environment configuration.
- Never commit API keys, passwords, access tokens, or other sensitive information.
- Use environment variables for local service credentials.
- Keep production credentials separate from local development configuration.

## 🌐 Live Deployment

- **Game:** [https://airbrawl.serverpod.space/](https://airbrawl.serverpod.space/)
- **Server API:** [https://airbrawl.api.serverpod.space/](https://airbrawl.api.serverpod.space/)
- **GitHub Repository:** [https://github.com/Swapnilbhabal/AirBrawl](https://github.com/Swapnilbhabal/AirBrawl)

## 🎯 Project Objective

The objective of AirBrawl is to make fighting games more interactive by transforming everyday smartphone hardware into an intuitive game controller.

By combining motion sensors, voice-powered interactions, 2D game mechanics, and backend technology, AirBrawl explores an alternative approach to mobile gaming where players physically participate in the action rather than relying solely on touchscreen controls.

## 🏆 Hackathon

Developed as part of the **LightHouse × Serverpod Hackathon**.

**Challenge 02 — Superpowers in Your Pocket**

## 👥 Team sudoroot

**Team Members**

| Name | GitHub Profile |
|---|---|
| Swapnil Bhabal | [@Swapnilbhabal](https://github.com/Swapnilbhabal) |
| Adesh Srivastava | [@AdeshSrivastava-06](https://github.com/AdeshSrivastava-06) |
| Aryan Nandvilkar | [@nandvilkararyan](https://github.com/nandvilkararyan) |
| Daksh Vaskar | [@Daksh171](https://github.com/Daksh171) |
| Arpit Turukmare | [@ArpitXopcodes](https://github.com/ArpitXopcodes) |

**Project Repository:** [AirBrawl](https://github.com/Swapnilbhabal/AirBrawl)

---

*AirBrawl — Move. Fight. Conquer.* 🥊