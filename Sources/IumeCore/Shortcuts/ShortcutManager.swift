import Foundation
import Carbon
import AppKit
import Combine

/// Action types triggered by keyboard shortcuts.
public enum ShortcutAction: String, CaseIterable, Codable, Hashable, Sendable {
    case focusLeft = "Focus Left"
    case focusRight = "Focus Right"
    case focusUp = "Focus Up"
    case focusDown = "Focus Down"
    case moveColumnLeft = "Move Column Left"
    case moveColumnRight = "Move Column Right"
    case toggleZoom = "Toggle Zoom"
    case closeWindow = "Close Window"
    case cycleNext = "Cycle Next Window"
    case cyclePrev = "Cycle Previous Window"
    case scrollLeft = "Scroll Viewport Left"
    case scrollRight = "Scroll Viewport Right"
    case cycleWidth = "Cycle Column Width"
    case cycleWidthBackward = "Cycle Column Width (Backward)"
    case nudgeWider = "Nudge Column Wider"
    case nudgeNarrower = "Nudge Column Narrower"
    case centerColumn = "Center Column"
    case fullWidth = "Full Width"
    case stackLeft = "Pull / Stack into Left Column"
    case stackRight = "Pull / Stack into Right Column"
    case unstack = "Pop / Unstack Window"
    case toggleTabbedMode = "Toggle Stacked vs. Tabbed Column"
    case tabSameAppWindows = "Tab Windows of Same App Together"
    case tabAllSameAppWindows = "Tab All Same-App Windows"
    case nextTab = "Next Tab in Column"
    case prevTab = "Previous Tab in Column"
    case newTab = "New Tab in Column"
    case closeTab = "Close Active Tab"
    case detachTab = "Detach Active Tab into Its Own Column"
    case toggleTabBarPin = "Keep Tab Bar Visible"
    case ungroupActiveTab = "Ungroup All Tabs in Active Column"
    case selectTab1 = "Select Tab 1"
    case selectTab2 = "Select Tab 2"
    case selectTab3 = "Select Tab 3"
    case selectTab4 = "Select Tab 4"
    case selectTab5 = "Select Tab 5"
    case selectTab6 = "Select Tab 6"
    case selectTab7 = "Select Tab 7"
    case selectTab8 = "Select Tab 8"
    case selectLastTab = "Select Last Tab (Tab 9)"
    case moveTabLeft = "Reorder Active Tab Left"
    case moveTabRight = "Reorder Active Tab Right"
    case renameTab = "Rename Active Tab"
    case toggleCollapseTabGroup = "Toggle Collapse Tab Group"
    case duplicateTab = "Duplicate Active Tab"
    case closeOtherTabs = "Close Other Tabs in Group"
    case sendToNextDisplay = "Send to Next Display"
    case sendToNextDisplayFollow = "Send to Next Display & Follow"
    case switchWorkspace1 = "Switch to Workspace 1"
    case switchWorkspace2 = "Switch to Workspace 2"
    case switchWorkspace3 = "Switch to Workspace 3"
    case switchWorkspace4 = "Switch to Workspace 4"
    case switchWorkspace5 = "Switch to Workspace 5"
    case switchWorkspace6 = "Switch to Workspace 6"
    case switchWorkspace7 = "Switch to Workspace 7"
    case switchWorkspace8 = "Switch to Workspace 8"
    case switchWorkspace9 = "Switch to Workspace 9"
    case moveWorkspace1 = "Move Window to Workspace 1"
    case moveWorkspace2 = "Move Window to Workspace 2"
    case moveWorkspace3 = "Move Window to Workspace 3"
    case moveWorkspace4 = "Move Window to Workspace 4"
    case moveWorkspace5 = "Move Window to Workspace 5"
    case moveWorkspace6 = "Move Window to Workspace 6"
    case moveWorkspace7 = "Move Window to Workspace 7"
    case moveWorkspace8 = "Move Window to Workspace 8"
    case moveWorkspace9 = "Move Window to Workspace 9"
    case kickstart = "Kickstart & Arrange Windows"
    case stopAndRestore = "Stop & Restore Windows"
    case toggleAppsEdgeTogether = "Toggle Apps Edge Together"
    case toggleMagneticSnapping = "Toggle Magnetic Window Snapping"
    case toggleLoopMode = "Toggle Loop Mode (Circular Strip)"
    case openSettings = "Open Settings"
    case focusFirst = "Focus First Column"
    case focusLast = "Focus Last Column"
    case nudgeStackTaller = "Nudge Stacked Window Taller"
    case nudgeStackShorter = "Nudge Stacked Window Shorter"
    case equalizeStackHeights = "Equalize Stack Heights"
    case toggleFloatWindow = "Float / Unfloat Active Window"
    case throwSpaceLeft = "Throw Window to Left Space"
    case throwSpaceRight = "Throw Window to Right Space"
    case focusDisplay1 = "Focus Display 1"
    case focusDisplay2 = "Focus Display 2"
    case focusDisplay3 = "Focus Display 3"
    case reevaluateWindows = "Re-evaluate Windows"
    case relaunchIume = "Relaunch Iume"
    case toggleOverview = "Toggle Strip Overview"
    case cycleLayoutMode = "Cycle Layout Mode (Strip / Grid / Row / Column / Tall / Wide / BSP)"
    case tileAllToGrid = "Tile Open Windows to Grid"
    case tileAllToTall = "Tile Open Windows to Tall"
    case balanceSizes = "Balance All Window Sizes"
    case swapWindowWithMain = "Swap Active Window with Main"
    case snapLeftHalf = "Snap to Left Half"
    case snapRightHalf = "Snap to Right Half"
    case snapTopHalf = "Snap to Top Half"
    case snapBottomHalf = "Snap to Bottom Half"
    case snapTopLeft = "Snap to Top-Left Quarter"
    case snapTopRight = "Snap to Top-Right Quarter"
    case snapBottomLeft = "Snap to Bottom-Left Quarter"
    case snapBottomRight = "Snap to Bottom-Right Quarter"
    case snapFirstThird = "Snap to First Third"
    case snapCenterThird = "Snap to Center Third"
    case snapLastThird = "Snap to Last Third"
    case snapMaximize = "Maximize Active Window"
    case snapAlmostMaximize = "Almost Maximize Window"
    case snapCenter = "Center Active Window"
    case scaleLarger = "Expand Window (Larger)"
    case scaleSmaller = "Shrink Window (Smaller)"
    case openRadialMenu = "Open Radial Snap Menu (Loop Style)"
    case openCustomBoxGrid = "Open Custom Box & Grid Studio"
    case showCheatsheet = "Show Keyboard Shortcut Cheatsheet"
}

/// Global shortcut manager using native Carbon EventHotKey APIs.
@MainActor
public final class ShortcutManager {
    public static let shared = ShortcutManager()
    
    public var onShortcutTriggered: ((ShortcutAction) -> Void)?
    
    private var registeredHotKeys: [UInt32: (EventHotKeyRef, ShortcutAction)] = [:]
    private var eventHandlerRef: EventHandlerRef?
    private var cancellables = Set<AnyCancellable>()
    
    public init() {
        installEventHandler()
        observeSettings()
    }
    
    private func observeSettings() {
        SettingsStore.shared.$shortcutBindings
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.registerDefaultShortcuts()
                }
            }
            .store(in: &cancellables)
        
        SettingsStore.shared.$useLegacyOptionShortcuts
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.registerDefaultShortcuts()
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Registration
    
    public func registerDefaultShortcuts() {
        unregisterAll()
        
        let bindings = SettingsStore.shared.shortcutBindings.isEmpty
            ? ShortcutCatalog.defaults()
            : SettingsStore.shared.shortcutBindings
        
        var nextId: UInt32 = 1
        var seenChords = Set<ShortcutChord>()
        
        for binding in bindings {
            for chord in binding.chords {
                guard chord.isValidShortcut else { continue }
                guard seenChords.insert(chord).inserted else { continue }
                register(action: binding.action, keyCode: chord.keyCode, modifiers: chord.modifiers, id: nextId)
                nextId += 1
            }
        }
        
        // Legacy Option Key Secondary Fallbacks (if enabled)
        if SettingsStore.shared.useLegacyOptionShortcuts {
            for binding in ShortcutCatalog.legacyBindings() {
                for chord in binding.chords {
                    guard chord.isValidShortcut else { continue }
                    guard seenChords.insert(chord).inserted else { continue }
                    register(action: binding.action, keyCode: chord.keyCode, modifiers: chord.modifiers, id: nextId)
                    nextId += 1
                }
            }
        }
    }
    
    public func register(action: ShortcutAction, keyCode: UInt32, modifiers: UInt32, id: UInt32) {
        let hotKeyID = EventHotKeyID(signature: OSType(0x49554D45), id: id) // 'IUME'
        var hotKeyRef: EventHotKeyRef?
        
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        
        if status == noErr, let ref = hotKeyRef {
            registeredHotKeys[id] = (ref, action)
        }
    }
    
    public func unregisterAll() {
        for (_, (ref, _)) in registeredHotKeys {
            UnregisterEventHotKey(ref)
        }
        registeredHotKeys.removeAll()
    }
    
    // MARK: - Private Event Handling
    
    private func installEventHandler() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        
        let handler: EventHandlerUPP = { _, event, userData in
            guard let event = event, let userData = userData else { return noErr }
            let selfRef = Unmanaged<ShortcutManager>.fromOpaque(userData).takeUnretainedValue()
            
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            
            if status == noErr {
                DispatchQueue.main.async {
                    selfRef.handleHotKey(id: hotKeyID.id)
                }
            }
            return noErr
        }
        
        InstallEventHandler(
            GetApplicationEventTarget(),
            handler,
            1,
            &eventType,
            selfPtr,
            &eventHandlerRef
        )
    }
    
    private func handleHotKey(id: UInt32) {
        if let (_, action) = registeredHotKeys[id] {
            onShortcutTriggered?(action)
        }
    }
}
