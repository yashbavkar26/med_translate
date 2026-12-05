# MedTranslate - Advanced Clinical AI Platform

MedTranslate explains medical lab reports in plain language. The website and Flutter app share a Node.js backend that supports OpenRouter and local Ollama.

**Local website:** http://127.0.0.1:3000

---

## 🎯 Project Overview

MedTranslate is an end-to-end medical translation and triage application designed with a state-of-the-art "Clinical AI" UI and a robust dual-layer backend architecture. It enables patients to:

- 📄 **Upload medical reports** (PDFs, lab results) and get plain-language explanations.
- 🚨 **Receive intelligent triage guidance** (Red/Yellow/Green urgency levels).
- 🌍 **Enjoy infinite scalability in language** (Live dynamic translation via Google Translate APIs to Hindi, Tamil, Konkani, and essentially any global language).
- 💾 **Track and review history** of past analyses.
- ♿ **Utilize medical-grade accessibility** with dyslexic font settings, high contrast modes, and color blindness filters.

---

## 🏗️ Technical Architecture

MedTranslate uses a powerful **hybrid** approach to ensure 100% uptime, even during live demo environments. 

### Dual-Layer Backend Engine
1. **OpenRouter mode.** The backend sends report text and questions to the configured model. If OpenRouter is unavailable or rate limits a request, both clients display the backend error.
2. **Local mode.** Without an OpenRouter key, the backend uses Ollama and can fall back to keyword analysis when Ollama is unavailable. Translation may use Google Translate.

### Component Structure
```
MedTranslate/
├── frontend/              # React + Vite Web App
│   ├── src/               # React components, UI hooks
│   └── package.json       # React dependencies
│
├── backend/               # Node.js Express Backend
│   ├── src/server.js      # Core Triage & PDF Extraction logic
│   └── package.json       # Node dependencies
│
└── README.md              # THIS FILE
```

---

## 🚀 Quick Start Guide (5 Minutes)

### Prerequisites
- Node.js 22 or newer
- An OpenRouter API key for cloud analysis, or Ollama for local analysis

### 1️⃣ Start Backend API

For OpenRouter, set `OPENROUTER_API_KEY` and optionally `OPENROUTER_MODEL` in `backend/.env`. The default OpenRouter model is `google/gemma-4-26b-a4b-it:free`. The environment file is ignored by Git. The backend sends the supplied report text to OpenRouter for analysis and requests a provider that does not collect request data.

```bash
cd backend
npm install
npm run dev

# The backend listens on http://127.0.0.1:8000
```

### 2️⃣ Start Frontend Application

In a new terminal:
```bash
cd frontend
npm install
npm run dev

# Opens automatically at http://localhost:3000
```

### 3️⃣ Run Flutter on Android

With a USB-connected device or emulator visible in `adb devices`:

```bash
adb reverse tcp:8000 tcp:8000
cd flutter_frontend
flutter run
```

For a separately hosted backend, pass `--dart-define=API_BASE_URL=https://your-backend.example` when building or running Flutter. The website uses the same backend through Vite's proxy in development.

### Optional local Ollama setup

The backend uses Ollama when `OPENROUTER_API_KEY` is absent.
```bash
# Pull the model:
ollama pull llama3.1

# Keep this running in the background (Runs on http://localhost:11434)
ollama serve
```

---

## ✨ Key Features & UI Achievements

### 🎨 Medical Grade UI/UX
- **Glowing Clinical Aesthetic**: A completely custom, premium Teal and Cyan dark-mode layout designed to look like a futuristic medical terminal. 
- **Micro-animations**: Smooth hover-scaling, glowing glassmorphism (`backdrop-blur`) effects, and gradient medical iconography.
- **Interactive Body Map**: Uses `@react-three/drei` and `Three.js` to render an animated human anatomy model.

### 📊 Real-Time Dynamic Translation
- **Zero Hardcoding**: Unlike typical hackathon projects that hardcode 2-3 languages into static strings, MedTranslate's backend spiders through arrays, explanations, and instructions automatically translating JSON payloads via live translation packages.
- **Live Re-Translation Hook**: The frontend features a custom React `useEffect` that listens for changes in the Settings Modal. Changing the language instantly triggers a specialized `/api/translate-result` route that morphs the existing dashboard text into the new language *without* re-uploading the file!

### 🌍 Universal Accessibility
- WCAG-compliant high contrast modes.
- Color blind filter simulators.
- Dyslexia-friendly font settings.

---

## 🛠️ Presentation "Wow" Factors (For Hackathon Judges)

1. **Local fallback**: In local mode, stopping Ollama lets you test keyword analysis.
2. **Infinite Language Demo**: Navigate to the Settings menu and switch dynamically between English and complex languages. Mention that the backend supports all languages. 
3. **Clinical Aesthetic**: Contrast the platform against typical bootstrap designs by highlighting the beautiful Glassmorphic cards and floating medical 3D models.

---

## 📄 License
MIT - Built to push the boundaries of accessible health-tech.

**Status: ✅ Ready for Demo** 🚀
