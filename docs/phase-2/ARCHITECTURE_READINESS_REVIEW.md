# Iume Phase 2 — Architecture Readiness Review (Part 1.6)

**Date:** 2027-01-01  
**Source Reviewed:** `docs/phase-2/EXISTING_VS_NEW_ARCHITECTURE.md`, `Sources/IumeCore/`, `crates/iume_engine/`  
**Scope:** Pre-implementation readiness audit only. **Zero MorphGlass production code implemented.**

---

## 1. Executive Assessment

The architecture mapping in `EXISTING_VS_NEW_ARCHITECTURE.md` is sound and preserves Iume's protected layout, physics, and Rust subsystems. All Phase 2 Morph modules (`MorphSupport`, `Context`, `FeatureRegistry`, `Trigger`, `Panels`, `FileDrop`, `Safety`, `WindowJoin`) can be introduced under `Sources/IumeCore/Morph/` without rewriting `LayoutEngine`, `BoxTilingEngine`, `MagneticWindowEngine`, `SpringState`, `ScrollController`, or `crates/iume_engine`.

---

## 2. Specific Audit Checks

### 2.1 Duplicate Managers
- **Status:** **PASS (Guarded)**
- `PermissionManager.shared`, `MouseStateKeeper`, `DisplayManager`, and `SettingsStore.shared` remain the single owners of Accessibility trust, left-mouse tracking, display geometry, and preferences.
- **Requirement for Phase 2:** `Morph/Safety/MorphPermissionService` must wrap/extend `PermissionManager.shared` rather than creating a second `AXIsProcessTrusted` watchdog. `Morph/Panels/` must consolidate `NonActivatingOverlayPanel` (`Overlays.swift`) and `VisualEffectBlur` (`MinimapHUDView.swift`) rather than adding another panel/blur wrapper.

### 2.2 Conflicting State Ownership
- **Status:** **PASS WITH GUARDRAILS**
- `WorkspaceManager.shared` owns `DisplayWorkspace` state, `activeDisplayId`, and `WindowController` mutations.
- `ScrollController` owns `currentOffset`, `springState`, and `isWindowDragActive`.
- **Requirement for Phase 2:** `WindowJoin` must mutate columns/tabs only through `WorkspaceManager` and `LayoutEngine` (`combineWindow`, `tabSameAppWindows`, `detachTab`, `ungroupAllTabs`) and never write directly to `WindowController` frames outside `WorkspaceManager.applyLayout`.

### 2.3 Duplicate Gesture Recognizers
- **Status:** **PASS WITH GUARDRAILS**
- Existing global monitors: `ScrollController` (`CGEvent.tapCreate` for `.scrollWheel`), `MouseStateKeeper` (global left-mouse down/drag/up), and `InteractionManager` (`NSEvent.addGlobalMonitorForEvents(.mouseMoved)`).
- **Requirement for Phase 2:** `Morph/Trigger/` must reuse `MouseStateKeeper` for drag state and only register a listen-only `.flagsChanged` tap/monitor for `DoubleTapModifierDetector` plus lightweight edge-dwell tracking—never a second `.scrollWheel` or left-mouse tap.

### 2.4 Unclear Lifecycle Ownership & Retain Cycles
- **Status:** **ACTIONABLE IN PHASE 2A**
- `AXUIElement` references and `NotificationCenter` / Combine observers can leak if stored in long-lived `MorphContext` snapshots.
- **Requirement for Phase 2:** `MorphContext` must store lightweight value types (`WindowId`, `pid`, `CGRect`, `bundleIdentifier`) rather than retained `AXUIElement`s, and `MorphEventBus` must use weak-referenced or token-cancelled subscriptions.

### 2.5 Unnecessary Abstractions
- **Status:** **PASS**
- `MorphFeatureRegistry` explicitly rejects dynamic third-party plugin loading in favor of a static, typed internal catalog.

### 2.6 Existing Functionality Reusable by MorphGlass
- `LayoutEngine` (`groupWindows`, `detachTab`, `ungroupAllTabs`, `createTabGroup`) & `TabBarOverlayController`
- `BoxTilingEngine` (Grid/Tall/Wide/Columns) & `MagneticWindowEngine` (`snapRadius = 36`, `breakawayThreshold = 160`)
- `GroupingPreviewOverlayController` (drag-to-group preview)
- `LayoutPersistenceManager` (`WindowSignature` durable window matching + `isRunningTests` isolation)
- `SettingsMemoryManager` (atomic JSON + `UserDefaults` backup)

### 2.7 Missing Dependency Boundaries
- **Status:** **ACTIONABLE IN PHASE 2A/2C**
- `WindowPreviewCapturer.swift` currently uses `CGWindowListCreateImage` (deprecated on macOS 15+). Phase 2 should introduce a protocol boundary in `Morph/Safety/` / `MorphSupport/` so Screen Recording and preview capture can migrate cleanly to `ScreenCaptureKit` (`SCScreenshotManager`, macOS 14+).
- Protocol boundaries (`MorphContextProviding`, `MorphPermissionProviding`, `FileOperationCoordinating`) are required so `IumeCoreTests` can test `Morph/` logic without live WindowServer or TCC prompts.

### 2.8 Accessibility & Reduced Motion
- **Status:** **ACTIONABLE IN PHASE 2B**
- `MorphPanelController` must expose `NSAccessibility` roles/labels, support keyboard navigation (`Esc`, `Tab`, arrow keys, `Return`), and respect `NSWorkspace.shared.accessibilityDisplayShouldReduceMotion` when animating panel entrances/transitions.

### 2.9 Settings Persistence Conflicts
- **Status:** **PASS (Guarded)**
- All new Phase 2 settings keys in `SettingsStore` / `SettingsSnapshot` must be additive with `Codable` defaults (so existing `settings_memory.json` files decode without data loss), included in `resetToDefaults()`, and tested via `IsolatedSettingsFixture` (`Tests/IumeCoreTests/SettingsTestSupport.swift`).
