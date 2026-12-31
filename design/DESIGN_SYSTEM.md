# GymVia Rive Design System & Reusable Component Guide

This Rive project is structured as a modular **Design System + Component Library + Interactive App Screens** so you can easily add new screens, tweak themes once, and export individual `.riv` animation components directly into Flutter.

---

## 1. Folder Architecture

```text
gymvia-rive/
├── rive.yaml                        # Project entry config (main: WorkoutScreen)
├── DESIGN_SYSTEM.md                 # This guide (excluded from .riv builds)
├── scene.rml                        # Root WorkoutScreen, Global 4-Theme Engine & Overlay Stack
├── fonts/
│   └── Inter.ttf                    # Primary variable UI font (id: 0:10)
├── data/
│   ├── theme_tokens.rml             # Global GymViaTheme (0:60) color tokens + FontAsset
│   ├── view_models.rml              # SetItemVM (0:100) + WorkoutVM (0:200) state contracts
│   └── converters.rml               # Shared formulas, steppers, counters & formatters (0:301..0:345)
├── components/
│   ├── ui/                          # Cross-screen reusable UI atoms
│   │   ├── ios_status_bar.rml       # IosStatusBar (0:9000) — 9:41, Dynamic Island, theme battery
│   │   ├── theme_orb_button.rml     # ThemeOrbButton (0:9100) — 1-tap 4-color theme switcher
│   │   ├── focus_muscles_body.rml   # FocusMusclesBody (0:9200) — interactive 5-zone body silhouette
│   │   └── biceps_logo.rml          # BicepsLogo (0:9300) — animated biceps_logo.webp brand emblem
│   ├── mascot/                      # Exportable Gimo character animations (for Flutter)
│   │   ├── gimo_mascot.rml          # GimoMascot (0:1000) — Front-facing mascot & studio poses
│   │   ├── gimo_side_run.rml        # GimoSideRun (0:9700) — Shredded right-profile runner (240x240)
│   │   └── green_spin_overlay.rml   # GreenSpinOverlay (0:5000) — 360° Y-axis spotlight modal
│   ├── progress/                    # Exportable progress & transformation studio
│   │   ├── progress_studio.rml      # ProgressStudio (0:10500) + ProgressOverlays (0:10700)
│   │   └── transformation_studio.rml # TransformationStudio (0:10100) + TransformationOverlays (0:10300)
│   └── workout/                     # Exportable workout micro-interactions (for Flutter)
│       ├── set_check_button.rml     # SetCheckButton (0:2000) — spring check burst
│       ├── set_row.rml              # SetRow (0:3500) — weight/rep steppers + SetCheckButton
│       ├── rest_timer.rml           # RestTimerCard (0:2500) — 00:12 ring + 5s Amber GET READY!
│       └── celebration_overlay.rml  # CelebrationOverlay (0:3000) — workout complete celebration
└── screens/                         # Full-screen interactive flows (393 × 852)
    ├── auth_flow.rml                # AuthFlowShell (0:6000) — Entry, Sign In, Sign Up, Forgot, Email
    ├── onboarding_flow.rml          # OnboardingFlowShell (0:7000) — 6 visual onboarding steps
    ├── app_shell.rml                # AppShell (0:8000) — Home, Progress (Transform), Plan, Coach + 5-Tab Floating Dock
    ├── gimo_studio.rml              # GimoStudio (0:9500) — Mascot Animation Playground (activeScreen=8)
    └── gimo_side_run_screen.rml     # GimoRunScreen (0:9900) — Shredded Right-Profile Goal Track (activeScreen=9)
```

### Rive Editor Canvas Layout
- **Row 1 (`y = 0`) — Full iPhone Screens (`393 × 852`)**: `WorkoutScreen` → `AuthFlowShell` → `OnboardingFlowShell` → `AppShell` → `CelebrationOverlay` → `GreenSpinOverlay`
- **Row 2 (`y = 1020`) — Reusable Components**: `IosStatusBar` → `ThemeOrbButton` → `FocusMusclesBody` → `GimoMascot` → `SetCheckButton` → `SetRow` → `RestTimerCard`

---

## 2. Global Theme Tokens (`data/theme_tokens.rml`)

Bind any `<SolidColor>` on any component or screen to `GymViaTheme` (`0:60`) so it updates automatically whenever the user cycles themes (`WorkoutVM.onbGoal`: `0=Mint`, `1=Coral`, `2=Gold`, `3=Sky`):

```xml
<SolidColor colorValue="FF18C973" name="C">
    <DataBindContext sourcePathIds="0:60-0:65" propertyKey="37"/>
</SolidColor>
```

| Token ID | Name | Role | Mint (0) | Coral (1) | Gold (2) | Sky (3) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `0:60-0:62` | `bgCanvas` | Screen canvas background | `#F4F7F5` | `#FCF6F3` | `#FCF9F1` | `#F3F9FD` |
| `0:60-0:63` | `bgCard` | Elevated card surface | `#FFFFFF` | `#FFFFFF` | `#FFFFFF` | `#FFFFFF` |
| `0:60-0:64` | `bgMintSoft` | Soft tinted pill/badge bg | `#EAFBF1` | `#FFEFE8` | `#FFF7E3` | `#E8F6FE` |
| `0:60-0:65` | `accentMint` | Primary CTA & active accent | `#18C973` | `#FF6B35` | `#F59E0B` | `#0EA5E9` |
| `0:60-0:66` | `accentBright` | Glow / highlight ring | `#6EF7A9` | `#FFA982` | `#FCD34D` | `#7DD3FC` |
| `0:60-0:67` | `accentDeep` | High-contrast text on soft tint | `#0D7A44` | `#C93D10` | `#B46900` | `#0369A1` |
| `0:60-0:70` | `borderHairline` | Theme-tinted card/pill border | `#A8EBC2` | `#FFCBB4` | `#FCE0A2` | `#BAE6FD` |

---

## 3. Drop-In Reusable Components

Copy-paste any of these into a new screen or component — each owns its own state machine and data bindings:

| Component | Artboard ID | StateMachine ID | Size | Drop-In Snippet |
| :--- | :--- | :--- | :--- | :--- |
| `IosStatusBar` | `0:9000` | `0:9010` | `393×48` | `<NestedArtboardLayout artboardId="0:9000" instanceWidth="393" instanceHeight="48"><NestedStateMachine animationId="0:9010"/></NestedArtboardLayout>` |
| `ThemeOrbButton` | `0:9100` | `0:9110` | `34×34` | `<NestedArtboardLayout artboardId="0:9100" instanceWidth="34" instanceHeight="34"><NestedStateMachine animationId="0:9110"/></NestedArtboardLayout>` |
| `FocusMusclesBody` | `0:9200` | `0:9210` | `140×220` | `<NestedArtboard artboardId="0:9200" x="0" y="0"><NestedStateMachine animationId="0:9210"/></NestedArtboard>` |
| `BicepsLogo` | `0:9300` | `0:9310` | `120×120` | `<NestedArtboard artboardId="0:9300" x="0" y="0"><NestedStateMachine animationId="0:9310"/></NestedArtboard>` |
| `GimoMascot` | `0:1000` | `0:1100` | `240×240` | `<NestedArtboard artboardId="0:1000" x="0" y="0"><NestedStateMachine animationId="0:1100"/></NestedArtboard>` |
| `GimoSideRun` | `0:9700` | `0:9710` | `240×240` | `<NestedArtboard artboardId="0:9700" x="0" y="0"><NestedStateMachine animationId="0:9710"/></NestedArtboard>` |
| `SetCheckButton` | `0:2000` | `0:2100` | `38×38` | `<NestedArtboardLeaf artboardId="0:2000"><NestedStateMachine animationId="0:2100"/></NestedArtboardLeaf>` |
| `SetRow` | `0:3500` | `0:3600` | `325×44` | `<NestedArtboardLayout artboardId="0:3500" dataBindPathIds="0:200-0:211" instanceWidth="325" instanceHeight="44"><NestedStateMachine animationId="0:3600"/></NestedArtboardLayout>` |
| `RestTimerCard` | `0:2500` | `0:2600` | `353×72` | `<NestedArtboardLayout artboardId="0:2500" instanceWidth="353" instanceHeight="72"><NestedStateMachine animationId="0:2600"/></NestedArtboardLayout>` |
| `TransformationStudio` | `0:10100` | `0:10110` | `393×658` | `<NestedArtboard artboardId="0:10100" x="0" y="0"><NestedStateMachine animationId="0:10110"/></NestedArtboard>` |
| `TransformationOverlays` | `0:10300` | `0:10310` | `393×852` | `<NestedArtboard artboardId="0:10300" x="0" y="0"><NestedStateMachine animationId="0:10310"/></NestedArtboard>` |
| `ProgressStudio` | `0:10500` | `0:10510` | `393×658` | `<NestedArtboard artboardId="0:10500" x="0" y="0"><NestedStateMachine animationId="0:10510"/></NestedArtboard>` |
| `ProgressOverlays` | `0:10700` | `0:10710` | `393×852` | `<NestedArtboard artboardId="0:10700" x="0" y="0"><NestedStateMachine animationId="0:10710"/></NestedArtboard>` |

---

## 4. Reserved ID Namespaces (Zero Collisions)

When adding a new component or screen, pick the next unused block:

- `0:10` – `0:99` — Fonts & `GymViaTheme` (`data/theme_tokens.rml`)
- `0:100` – `0:299`, `0:350` – `0:399` — `SetItemVM` & `WorkoutVM` (`data/view_models.rml`)
- `0:301` – `0:349` — Converters & formulas (`data/converters.rml`)
- `0:1000` – `0:1299` — `GimoMascot` (`components/mascot/gimo_mascot.rml`)
- `0:2000` – `0:2299` — `SetCheckButton` (`components/workout/set_check_button.rml`)
- `0:2500` – `0:2799` — `RestTimerCard` (`components/workout/rest_timer.rml`)
- `0:3000` – `0:3299` — `CelebrationOverlay` (`components/workout/celebration_overlay.rml`)
- `0:3500` – `0:3799` — `SetRow` (`components/workout/set_row.rml`)
- `0:4000` – `0:4999` — `WorkoutScreen` root (`scene.rml`)
- `0:5000` – `0:5299` — `GreenSpinOverlay` (`components/mascot/green_spin_overlay.rml`)
- `0:6000` – `0:6999` — `AuthFlowShell` (`screens/auth_flow.rml`)
- `0:7000` – `0:7999` — `OnboardingFlowShell` (`screens/onboarding_flow.rml`)
- `0:8000` – `0:8999` — `AppShell` (`screens/app_shell.rml`)
- `0:9000` – `0:9099` — `IosStatusBar` (`components/ui/ios_status_bar.rml`)
- `0:9100` – `0:9199` — `ThemeOrbButton` (`components/ui/theme_orb_button.rml`)
- `0:9200` – `0:9299` — `FocusMusclesBody` (`components/ui/focus_muscles_body.rml`)
- `0:9300` – `0:9399` — `BicepsLogo` (`components/ui/biceps_logo.rml`)
- `0:9500` – `0:9699` — `GimoStudio` (`screens/gimo_studio.rml`)
- `0:9700` – `0:9899` — `GimoSideRun` (`components/mascot/gimo_side_run.rml`)
- `0:9900` – `0:9999` — `GimoRunScreen` (`screens/gimo_side_run_screen.rml`)
- `0:10100` – `0:10299` — `TransformationStudio` (`components/progress/transformation_studio.rml`)
- `0:10300` – `0:10499` — `TransformationOverlays` (`components/progress/transformation_studio.rml`)
- `0:10500` – `0:10699` — `ProgressStudio` (`components/progress/progress_studio.rml`)
- `0:10700` – `0:10899` — `ProgressOverlays` (`components/progress/progress_studio.rml`)
- **`0:10900+`** — Available for your next custom UI components or new screens!

---

## 5. How to Add a New Screen in 4 Steps

1. Create `screens/<new_screen>.rml` using the next free ID block (e.g., `0:9500`–`0:9999`), with `<LayoutComponentStyle layoutTypeValue="stack"/>` on the Artboard.
2. Drop in `IosStatusBar` (`0:9000`), `ThemeOrbButton` (`0:9100`), `GimoMascot` (`0:1000`), and bind fills/strokes to `GymViaTheme` (`0:60-0:62..0:70`).
3. Park the screen's root `<Node>` at `y="1200", opacity="0"` when inactive, and slide it to `y="0", opacity="1"` when `WorkoutVM.activeScreen == <new_id>` (e.g., `8`).
4. Mount `<NestedArtboard artboardId="0:9500" ...>` in `scene.rml` and run `rive --verify .`!

---

## 6. Exporting for Flutter

- **Verify build**: `rive --verify .`
- **Live preview**: `rive .`
- **Export `.riv` / `.rev`**: Use `rive --publish=local .` (signed `.riv`) or type `rev` in the live preview terminal for an editable `.rev`.
- In Flutter, load the `.riv` and mount only the animated artboards you need (`GimoMascot`, `SetCheckButton`, `RestTimerCard`, `FocusMusclesBody`, `CelebrationOverlay`, `GreenSpinOverlay`) inside your native Flutter screens, binding their ViewModel properties directly to Flutter state.
