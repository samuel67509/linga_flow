# LingaFlow 🌍

**Learn languages. Connect with the world.**

LingaFlow is a multilingual language-learning platform built with Flutter. It provides an engaging learning experience designed to help learners develop vocabulary and language skills through structured lessons and interactive activities.

The platform starts with Spanish and is designed to expand to additional languages, including Russian, Mandarin Chinese, French and more.

## ✨ Features

- **Multilingual learning:** A platform designed to support multiple languages.
- **Structured lessons:** Organised learning content across proficiency levels.
- **CEFR levels:** Learning content structured from A1 to C1.
- **Interactive learning:** Vocabulary exercises and learning activities.
- **Audio support:** Text-to-speech integration for language learning.
- **Learning progress:** Track completed lessons and learning progress.
- **Responsive interface:** Designed for web and different screen sizes.

## 🌐 Languages

Initial language offerings:

- Spanish

Additional languages can be introduced as the platform grows.

## 🛠️ Technology Stack

- **Framework:** Flutter
- **Language:** Dart
- **Navigation:** go_router
- **State management:** Provider
- **Content management:** JSON-based lesson data
- **Progress tracking:** ProgressService
- **Deployment target:** Flutter Web

## 📁 Project Structure

```text
linga_flow/
├── lib/
│   ├── data/
│   ├── models/
│   ├── screens/
│   ├── services/
│   ├── widgets/
│   └── main.dart
│
├── assets/
│   └── lessons/
│
├── web/
│   ├── icons/
│   ├── index.html
│   └── manifest.json
│
├── pubspec.yaml
└── README.md
```

*The structure above is an overview; actual folders may differ.*

## 🚀 Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- Visual Studio Code or Android Studio

### Installation

Clone the repository:

```bash
git clone YOUR_REPOSITORY_URL
```

Navigate into the project:

```bash
cd linga_flow
```

Install dependencies:

```bash
flutter pub get
```

Run the application:

```bash
flutter run -d chrome
```

### Build for Web

To create a production web build:

```bash
flutter build web --release
```

The generated website files will be available in:

```text
build/web/
```

## 📚 Learning Content

LingaFlow uses structured JSON files to manage language lessons and vocabulary.

This approach makes it easier to introduce new languages, learning levels and lesson content without having to redesign the application.

## 🎯 Vision

LingaFlow aims to make language learning accessible, engaging and practical for learners around the world.

The long-term vision is to build a platform where people can learn different languages, develop communication skills and connect across cultures.

---

**LingaFlow — Learn languages. Connect with the world.**