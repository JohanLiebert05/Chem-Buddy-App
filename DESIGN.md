# ChemBuddy Design System (v4.1 — Pixel Material 3 Expressive + Fluid Spring Motion)

This document establishes the design tokens, motion physics, and layout guidelines for ChemBuddy — crafted with calm editorial hierarchy, responsive spring motion, and zero visual clutter.

---

## Color & Tonal Surface System

ChemBuddy uses Material 3 Expressive `DynamicSchemeVariant.tonalSpot` tonal elevation for both Dark and Light modes, avoiding hyper-saturated neon purples, colored card borders, or heavy black shadows.

### Dark Tonal Surface Ladder
| Role | Base Tone | Purpose |
|:---|:---|:---|
| `surfaceContainerLowest` | `#0B0C0E` | Deepest recessed wells and tracks |
| `surface` | `#101114` (+2.5% seed tint) | App scaffold canvas with soft top atmospheric wash |
| `surfaceContainerLow` | `#16181D` (+3.5% seed tint) | Primary cards, grouped containers, assistant messages |
| `surfaceContainer` | `#1B1D23` (+4.5% seed tint) | Floating dock, pill search bars, segmented controls, inner wells |
| `surfaceContainerHigh` | `#22252C` (+5.5% seed tint) | Interactive secondary controls and chips |
| `surfaceContainerHighest` | `#2B2E37` (+7.0% seed tint) | Progress tracks and elevated pill badges |

### Light Tonal Surface Ladder
| Role | Base Tone | Purpose |
|:---|:---|:---|
| `surface` | `#F6F7FB` | Crisp daylight scaffold canvas |
| `surfaceContainerLow` | `#FFFFFF` | Clean elevated cards with subtle `outlineVariant` hairline |
| `surfaceContainer` | `#EEF1F7` | Search pills, segmented tracks, and inner tonal wells |
| `surfaceContainerHigh` | `#E6EAF2` | Secondary interactive pills |

---

## Motion & Physics System

- **Tactile Press (`SpringPress`)**: Interruptible `SpringSimulation(mass: 1, stiffness: 520, damping: 35)` scaling to `0.968` with subtle specular highlight and drag cancellation.
- **Floating Capsule Navigation**: Physics-driven sliding indicator pill (`SpringDescription(mass: 1, stiffness: 420, damping: 33)`) with velocity-coupled horizontal stretch.
- **Spatial Page Transitions**: Material 3 Expressive `Cubic(0.2, 0.0, 0.0, 1.0)` incoming glide paired with subtle depth recession (`scale: 0.972`, `-2.5%` parallax) on the underlying route.
- **3D Flashcard Flip**: Interruptible `SpringSimulation(mass: 1, stiffness: 280, damping: 28)` perspective Y-rotation.
- **Zero Idle Tickers**: Decorative/status tickers (such as voice mic pulse and empty-state emblems) remain completely stopped when idle, and `FadeSlideIn` drops `Opacity`/`Transform` layers once settled.

---

## Spacing & Grid System

ChemBuddy adheres to a strict 8-pixel base grid:
- space-1: 4px (micro-padding, badge insets)
- space-2: 8px (chip spacing, compact gaps)
- space-3: 12px (form field gaps, card sub-headers)
- space-4: 16px (standard card padding, screen gutters)
- space-5: 20px (screen margins, major section dividers)
- space-6: 24px (bottom nav clearance, section titles)
- space-8: 32px (hero bottom clearance, modal margins)

---

## Corner Radii
- radius-sm: 8px (buttons, badge chips, code blocks)
- radius-md: 12px (input fields, mini stat tiles)
- radius-lg: 16px (standard cards: AppCard, StatCard)
- radius-xl: 24px (bottom nav bar, modal sheets)
- radius-full: 999px (circular badges, pills, FABs)

---

## Typography Hierarchy
- Headings: System Geometric Sans (Inter, Segoe UI)
- Body: System Sans (Inter, Roboto)
- Math: TeX via flutter_math_fork

---

## Navigation Architecture (4 Flat + 1 Elevated Center)

```
[  Home  ]   [  Classes  ]   {  Ask AI  }   [  Library  ]   [  Profile  ]
  Tab 0         Tab 1           Center         Tab 3          Tab 4
```

1. Tab 0: Home
2. Tab 1: Classes & Attendance (Schedule + Attendance internal tabs)
3. Center Elevated: Ask ChemBuddy (AI Chemistry Companion)
4. Tab 3: Library (PDFs, Notes, Quizzes, Flashcard Decks)
5. Tab 4: Profile (Mastery Analytics, Weak Topics, Streak)
