<p align="center">
  <img src="assets/images/app_logo.png" alt="ChemBuddy logo" width="112" />
</p>

<h1 align="center">ChemBuddy</h1>

<p align="center">
  A chemistry study companion built with Flutter for BSc and MSc Chemistry students.<br />
  Offline-first learning, document reading, exam preparation, spectroscopy, reaction mechanisms, and attendance tracking in one place.
</p>

<p align="center">
  <sub>Built by Prajwal A Kambar</sub>
</p>

---

## Overview

ChemBuddy started as a personal tool for keeping up with MSc Chemistry coursework — attendance, lecture PDFs, spectroscopy problems, and named reactions — and grew into a full cross-platform study app. Most of the app works completely offline using local Hive storage, with optional Supabase sync and Gemini-backed AI features when signed in.

Additional documentation lives in [USER_MANUAL.md](USER_MANUAL.md), [RELEASE_NOTES.md](RELEASE_NOTES.md), and the `docs/` folder ([Study Mode](docs/STUDY_MODE.md), [Spectroscopy Solver](docs/SPECTROSCOPY_SOLVER.md), [Appearance](docs/APPEARANCE.md), [Performance](docs/PERFORMANCE.md)).

---

## What's Inside

### Study Tracks & Interactive Labs
- **Basics of Organic Chemistry (60 levels)** — short offline lessons, worked examples, timed practice, and progress tracking.
- **Basics of Inorganic Chemistry (60 levels)** — 12 chapters from quantum numbers and VSEPR up to CFT, organometallics, Wade's rules, EPR, and Mössbauer spectroscopy, paired with an interactive workbench (CFSE calculator, 18-electron rule, Wade cluster classifier, and point-group reference).
- **Curious & Intuition Lab** — visual motion-based playgrounds and 30 "what happens next?" chemistry challenges.

### Exam Intelligence
- Create subject-specific exam preparation projects and upload previous-year question papers (PDF/text), answer keys, lecture notes, and official syllabus files.
- Extracts questions, marks, sections, topics, and page references across multiple exam years.
- Tracks recurring concepts, chapter-wise marks distributions, and syllabus topics that haven't shown up in recent papers.
- Generates evidence-based probable questions and formatted, downloadable **practice question paper PDFs** with separate **suggested answer-key PDFs** (currently limited to **2 generated papers per day** while in testing).
- Includes a timed practice exam runner with rubric-based self-evaluation and one-tap conversion of weak questions into flashcards.

### PDF Reader
- Cross-platform in-app PDF viewer built on `pdfx` and `syncfusion_flutter_pdf` with lazy page rendering.
- Collapsible sidebar with page thumbnails, embedded PDF bookmarks/table of contents, and full-text search with page snippets.
- Zoom (`50%–300%`), fit-to-width, fit-to-page, 90° rotation, full-screen reading, night-invert filter, and keyboard shortcuts on desktop/web.
- Persistent highlights, page notes, and custom bookmarks stored per account, plus direct links into the PDF Study Hub (summaries, quizzes, flashcards, and grounded Q&A).

### Smart Flashcards
- Spaced-repetition study queue (SM-2) with `Again / Hard / Good / Easy` scheduling and 6 study modes (`Learn`, `Revision`, `Due Today`, `Weak Cards`, `Random`, `Test Mode`).
- Supports 8 card formats (Q&A, definition, formula, fill-in-the-blank, reaction/mechanism, comparison, application, and MCQ) generated from PDFs, notes, or topics.
- Full management dashboard: search, filter, edit, duplicate, move between decks, archive/restore, CSV/JSON export, individual/bulk deletion, and a **Delete Older Flashcards** cleanup tool (`7d / 30d / 90d / 6m / custom date range` with live preview before confirming).
- Real 7-day study activity and retention analytics computed from saved review history.

### Chemistry Workbenches & Reference
- **Ask ChemBuddy** — chemistry assistant with compact modes (`Quick`, `Simple`, `Exam 2M/5M/10M/MSc`, `Mechanisms`, `PDF`), voice input, Viva practice, and PDF grounding.
- **Pericyclic Rules & FMO Workbench** — Hückel linear polyene MO solver, Woodward–Hoffmann parity & stereochemistry solver, and Diels–Alder FMO regioselectivity.
- **Reaction Predictor & Mechanism Atlas** — multi-step organic reaction prediction and animated electron-flow mechanisms across built-in named reactions.
- **Spectroscopy Hub** — IR, ¹H/¹³C NMR, DEPT, MS neutral-loss diagnostics, cross-spectral contradiction checks, and peak-to-atom SVG highlights.
- **ChemDraw Sketcher, Periodic Table, Virtual Labs, Compound & Peptide Libraries, and PubChem Lookup.**

### Newsletter & Everyday Tools
- **Chemistry Newsletter** — global chemistry feeds, an India regional chemistry & research section, and 18 curated long-form CURIOUS explainers with offline reading and bookmarks.
- **Smart Attendance & Timetable** — timetable import (including ML Kit OCR on mobile with manual review), multi-target attendance math (`75%–90%`), class reminders, and notes.

---

## Running Locally

### Prerequisites
- Flutter SDK (`3.x`, Dart SDK `^3.13.0`)
- Android Studio / Xcode for mobile builds, or Chrome for web

### Quick Start

```bash
git clone https://github.com/JohanLiebert05/Chem-Buddy-App.git
cd Chem-Buddy-App
flutter pub get
flutter run
```

To build for web:

```bash
flutter build web --release
```

Offline features (Study Modes, PDF viewer, Flashcards, Exam Intelligence local projects, Periodic Table, Attendance, Newsletter CURIOUS) work right away in guest mode with local Hive storage.

---

## Backend & AI Setup (Optional)

Cloud sync, Ask ChemBuddy, AI flashcard generation, and cloud answer-key enrichment use Supabase + Edge Functions. API keys for Gemini are kept strictly on the backend and never shipped inside the Flutter client.

1. Copy `.env.example` to `.env` and fill in your `SUPABASE_URL` and `SUPABASE_ANON_KEY` (or pass them via `--dart-define`).
2. Apply `supabase/schema.sql` and `supabase/migrations/20261219_exam_intelligence.sql` in the Supabase SQL Editor (includes Row-Level Security policies).
3. Deploy the Edge Functions and set your backend Gemini key(s):

```bash
supabase functions deploy ask-gemini-orchestrator
supabase functions deploy generate-flashcards
supabase secrets set GEMINI_API_KEY=your_gemini_api_key
```

---

## Testing

```bash
dart analyze
flutter test
```

Key test suites live in `test/`, covering navigation stability, PDF inspection & annotations, flashcard SM-2 & age-based cleanup, Exam Intelligence end-to-end extraction/quota/PDF export, pericyclic FMO math, reaction prediction, spectroscopy diagnostics, organic & inorganic study tracks, and attendance math.

---

## Android Permissions

ChemBuddy only requests permissions tied to active features:
- `CAMERA` — scanning physical timetables via OCR
- `POST_NOTIFICATIONS` / `SCHEDULE_EXACT_ALARM` / `RECEIVE_BOOT_COMPLETED` / `VIBRATE` — class and study reminders
- Storage Access Framework via `file_picker` for PDFs (no broad storage permission)

---

## Tech Stack

- **Framework:** Flutter & Dart
- **State Management:** Riverpod (`flutter_riverpod`)
- **Local Persistence:** Hive (`hive_flutter`, account-namespaced boxes) & `shared_preferences`
- **Cloud & AI Backend:** Supabase (`supabase_flutter`) + Edge Functions (Gemini API)
- **PDF & Documents:** `pdfx`, `syncfusion_flutter_pdf`, `file_picker`, `share_plus`
- **Charts & Math:** `fl_chart`, `flutter_math_fork`, `flutter_svg`, `flutter_markdown`
- **Mobile Utilities:** `google_mlkit_text_recognition`, `flutter_local_notifications`, `speech_to_text`, `webview_flutter`
