import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
public struct SettingsView: View {
    @ObservedObject private var settings = SettingsStore.shared
    @ObservedObject private var permissions = PermissionManager.shared
    @ObservedObject private var router = SettingsRouter.shared

    @State private var selectedPane: SettingsPaneID? = .general
    @State private var searchQuery: String = ""

    // Rules pane state
    @State private var selectedBundleID: String?
    @State private var showAddBundleSheet = false
    @State private var manualBundleID = ""

    // Shortcuts pane state
    @State private var shortcutFilter = ""

    // Diagnostics pane state
    @State private var showResetConfirmation = false
    @State private var diagnosticStatusMessage: String?

    public init() {}

    private var filteredPanes: [SettingsPaneID] {
        SettingsPaneID.allCases.filter { $0.matches(searchQuery) }
    }

    private var ungroupedTopPanes: [SettingsPaneID] {
        filteredPanes.filter { $0.section == nil && $0 == .general }
    }

    private var ungroupedBottomPanes: [SettingsPaneID] {
        filteredPanes.filter { $0.section == nil && $0 == .diagnostics }
    }

    private var groupedSections: [(title: String, panes: [SettingsPaneID])] {
        let order = ["Window Management", "Interface", "System"]
        return order.compactMap { sectionTitle in
            let items = filteredPanes.filter { $0.section == sectionTitle }
            return items.isEmpty ? nil : (sectionTitle, items)
        }
    }

    public var body: some View {
        NavigationSplitView {
            List(selection: $selectedPane) {
                ForEach(ungroupedTopPanes) { pane in
                    sidebarRow(pane)
                }

                ForEach(groupedSections, id: \.title) { group in
                    Section(group.title) {
                        ForEach(group.panes) { pane in
                            sidebarRow(pane)
                        }
                    }
                }

                ForEach(ungroupedBottomPanes) { pane in
                    sidebarRow(pane)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(
                min: SettingsMetrics.sidebarMin,
                ideal: SettingsMetrics.sidebarIdeal,
                max: SettingsMetrics.sidebarMax
            )
            .searchable(text: $searchQuery, placement: .sidebar, prompt: "Search settings")
        } detail: {
            detailContent(for: selectedPane ?? .general)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle((selectedPane ?? .general).title)
                .navigationSubtitle((selectedPane ?? .general).subtitle)
        }
        .frame(
            minWidth: SettingsMetrics.windowMinWidth,
            minHeight: SettingsMetrics.windowMinHeight
        )
        .onAppear {
            if let requested = SettingsRouter.consumeStoredRequest() ?? router.requestedPane {
                selectedPane = requested
                router.requestedPane = nil
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: SettingsRouter.notification)) { _ in
            if let requested = SettingsRouter.consumeStoredRequest() ?? router.requestedPane {
                selectedPane = requested
                router.requestedPane = nil
            }
        }
        .onChange(of: router.requestedPane) { _, newPane in
            if let newPane {
                selectedPane = newPane
                router.requestedPane = nil
            }
        }
    }

    private func sidebarRow(_ pane: SettingsPaneID) -> some View {
        Label(pane.title, systemImage: pane.symbol)
            .tag(pane)
    }

    @ViewBuilder
    private func detailContent(for pane: SettingsPaneID) -> some View {
        switch pane {
        case .general:
            generalPane
        case .strip:
            stripPane
        case .tabs:
            tabsPane
        case .motion:
            motionPane
        case .appearance:
            appearancePane
        case .shortcuts:
            shortcutsPane
        case .rules:
            rulesPane
        case .macSetup:
            MacSetupView()
        case .diagnostics:
            diagnosticsPane
        }
    }

    // MARK: - General

    private var generalPane: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill((settings.isEnabled ? Color.green : Color.orange).opacity(0.14))
                            .frame(width: 44, height: 44)
                        Image(systemName: settings.isEnabled ? "rectangle.3.group.fill" : "pause.circle.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(settings.isEnabled ? Color.green : Color.orange)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text(settings.isEnabled ? "Iume Strip Active" : "Iume Strip Paused")
                                .font(.headline)
                            StatusIndicator(
                                isGood: settings.isEnabled,
                                text: settings.isEnabled ? "Running" : "Paused"
                            )
                        }
                        Text(settings.isEnabled
                             ? "Scrollable window strip, shortcuts, and gestures are running."
                             : "Window management is paused. Enable to re-arrange the strip.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { settings.isEnabled },
                        set: { newValue in
                            if newValue {
                                LaunchHUDController.shared.performKickstart()
                            } else {
                                LaunchHUDController.shared.performStop()
                            }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }
                .padding(.vertical, 4)
            } header: {
                Text("Engine Status")
            }

            Section("Instant Control") {
                HStack(spacing: 10) {
                    Button {
                        LaunchHUDController.shared.performKickstart()
                    } label: {
                        Label("Kickstart & Re-arrange", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        LaunchHUDController.shared.performStop()
                    } label: {
                        Label("Stop & Restore Windows", systemImage: "stop.fill")
                    }
                    .buttonStyle(.bordered)
                }

                Button {
                    LaunchHUDController.shared.show()
                } label: {
                    Label("Open Slide Launch Control Overlay", systemImage: "rectangle.on.rectangle.angled")
                }
                .buttonStyle(.bordered)
            }

            Section("System Integration") {
                Toggle(isOn: $settings.launchAtLogin) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Launch Iume at Login")
                        Text("Automatically start the window strip when you sign in to macOS.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.checkbox)

                LabeledContent("Accessibility Permission") {
                    HStack(spacing: 10) {
                        StatusIndicator(
                            isGood: permissions.hasAccessibilityPermission,
                            text: permissions.hasAccessibilityPermission ? "Granted" : "Required"
                        )
                        if !permissions.hasAccessibilityPermission {
                            Button("Grant Access") {
                                permissions.requestPermissionExplicitly()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)

                            Button("Open Settings") {
                                permissions.openAccessibilityPreferences()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
            }

            Section {
                HStack {
                    Text("Iume Window Manager")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Vibecoded by BvesRoy")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Layout & Strip

    private var stripPane: some View {
        Form {
            Section("Live Strip Preview") {
                PreviewSurface {
                    LiveStripPreviewView(
                        windowGap: settings.appsEdgeTogether ? 0 : settings.windowGap,
                        edgeMargins: settings.edgeMargins,
                        columnRatio: settings.defaultColumnWidthRatio,
                        centerMode: settings.centerMode
                    )
                    .frame(height: 112)
                }
            }

            Section("Window Edges & Spacing") {
                Toggle(isOn: $settings.appsEdgeTogether) {
                    HStack(spacing: 8) {
                        Text("Apps Touch Edge-to-Edge")
                        if settings.appsEdgeTogether {
                            Text("EDGES LOCKED")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.14), in: Capsule())
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }
                .toggleStyle(.checkbox)

                Toggle("Snap Windows to Edges During Resize", isOn: $settings.edgeSnapping)
                    .toggleStyle(.checkbox)

                if !settings.appsEdgeTogether {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Gap Between Columns")
                            Spacer()
                            Text("\(Int(settings.windowGap)) px")
                                .font(.body.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $settings.windowGap, in: 0...32, step: 2)
                        Picker("Gap Presets", selection: Binding(
                            get: { nearestPreset(settings.windowGap, in: [0, 4, 8, 12, 16]) },
                            set: { settings.windowGap = $0 }
                        )) {
                            Text("0 px").tag(0.0)
                            Text("4 px").tag(4.0)
                            Text("8 px").tag(8.0)
                            Text("12 px").tag(12.0)
                            Text("16 px").tag(16.0)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Screen Edge Padding")
                        Spacer()
                        Text("\(Int(settings.edgeMargins.top)) px")
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(
                        value: Binding(
                            get: { settings.edgeMargins.top },
                            set: { settings.edgeMargins = EdgeMargins(top: $0, bottom: $0, left: $0, right: $0) }
                        ),
                        in: 0...32,
                        step: 2
                    )
                    Picker("Margin Presets", selection: Binding(
                        get: { nearestPreset(settings.edgeMargins.top, in: [0, 4, 8, 16]) },
                        set: { settings.edgeMargins = EdgeMargins(top: $0, bottom: $0, left: $0, right: $0) }
                    )) {
                        Text("0 px").tag(0.0)
                        Text("4 px").tag(4.0)
                        Text("8 px").tag(8.0)
                        Text("16 px").tag(16.0)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                Toggle("Smart Window Margins (Inset Oversized Apps)", isOn: $settings.smartWindowMargins)
                    .toggleStyle(.checkbox)

                Toggle("Disable Padding on Built-in MacBook Display", isOn: $settings.disablePaddingOnBuiltinDisplay)
                    .toggleStyle(.checkbox)
            }

            Section("Column Geometry") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Default Column Width")
                        Spacer()
                        Text("\(Int(settings.defaultColumnWidthRatio * 100))%")
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $settings.defaultColumnWidthRatio, in: 0.25...0.90, step: 0.05)
                    Picker("Width Presets", selection: Binding(
                        get: { nearestPreset(settings.defaultColumnWidthRatio, in: [0.33, 0.50, 0.66, 0.75]) },
                        set: { settings.defaultColumnWidthRatio = $0 }
                    )) {
                        Text("33%").tag(0.33)
                        Text("50%").tag(0.50)
                        Text("66%").tag(0.66)
                        Text("75%").tag(0.75)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            }

            Section("Strip Alignment & Insertion") {
                Picker("Center Focused Column", selection: $settings.centerMode) {
                    ForEach(CenterMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.radioGroup)

                Text(centerModeDescription(settings.centerMode))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker("New Window Placement", selection: $settings.insertionPolicy) {
                    ForEach(InsertionPolicy.allCases, id: \.self) { policy in
                        Text(policy.rawValue).tag(policy)
                    }
                }
                .pickerStyle(.menu)
            }

            Section("Displays") {
                Button {
                    WorkspaceManager.shared.sendFocusedColumnToNextDisplay(follow: true)
                } label: {
                    Label("Send Active Window to Next Display (⌃⌥N)", systemImage: "display.2")
                }
                .buttonStyle(.bordered)

                ForEach(WorkspaceManager.shared.displayManager.activeDisplays, id: \.id) { display in
                    let isDisabled = settings.disabledDisplayIds.contains(display.id)
                    Toggle(
                        "\(display.name) (\(Int(display.frame.width))×\(Int(display.frame.height)))",
                        isOn: Binding(
                            get: { !isDisabled },
                            set: { enabled in
                                if enabled {
                                    settings.disabledDisplayIds.removeAll { $0 == display.id }
                                } else if !settings.disabledDisplayIds.contains(display.id) {
                                    settings.disabledDisplayIds.append(display.id)
                                }
                                WorkspaceManager.shared.applyLayout(animated: true)
                            }
                        )
                    )
                    .toggleStyle(.checkbox)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Tabs & Grouping

    private var tabsPane: some View {
        Form {
            Section("Browser-Style Tab Grouping") {
                Toggle("Auto-Tab Same App Windows", isOn: $settings.autoTabSameAppWindows)
                    .toggleStyle(.checkbox)

                Picker("Grouping Policy", selection: $settings.smartGroupingPolicy) {
                    ForEach(SmartGroupingPolicy.allCases, id: \.self) { policy in
                        Text(policy.rawValue).tag(policy)
                    }
                }
                .pickerStyle(.segmented)

                Toggle("Compact Tab Bar Mode", isOn: $settings.tabBarCompactMode)
                    .toggleStyle(.checkbox)

                Toggle("Allow Cross-App Tab Grouping", isOn: $settings.allowCrossAppGrouping)
                    .toggleStyle(.checkbox)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Drag Detach Threshold")
                        Spacer()
                        Text("\(Int(settings.tabDetachThreshold)) px")
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $settings.tabDetachThreshold, in: 40...160, step: 5)
                }
            }

            Section("Tab Motion & Effects") {
                TabEffectsSettingsCard()
            }

            Section("Window Navigation") {
                Toggle("Wrap Around Strip Ends", isOn: $settings.wrapAroundFocus)
                    .toggleStyle(.checkbox)
                Toggle("Cycle Tabs Before Moving Between Columns", isOn: $settings.cycleTabsBeforeColumns)
                    .toggleStyle(.checkbox)
                Toggle("Full Width Toggle Restores Previous Size", isOn: $settings.fullWidthToggleRestoresRatio)
                    .toggleStyle(.checkbox)
            }

            Section {
                DisclosureGroup("Quick Actions & Testing") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Tab Actions")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], alignment: .leading, spacing: 8) {
                            Button("Tab Focused App") { WorkspaceManager.shared.tabSameAppWindows() }
                            Button("Tab All Windows") { WorkspaceManager.shared.tabAllSameAppWindows() }
                            Button("New Tab in Group") { WorkspaceManager.shared.addTabToFocusedColumn() }
                            Button("Close Tab") { WorkspaceManager.shared.closeActiveTab() }
                            Button("Detach Tab") { WorkspaceManager.shared.detachActiveTab() }
                            Button("Ungroup All") { WorkspaceManager.shared.ungroupFocusedTabGroup() }
                            Button("Reorder Left") { WorkspaceManager.shared.reorderActiveTabInFocusedColumn(direction: -1) }
                            Button("Reorder Right") { WorkspaceManager.shared.reorderActiveTabInFocusedColumn(direction: 1) }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Divider()

                        Text("Strip Actions")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], alignment: .leading, spacing: 8) {
                            Button("Focus Previous") { WorkspaceManager.shared.focusPreviousWindow() }
                            Button("Focus Next") { WorkspaceManager.shared.focusNextWindow() }
                            Button("Focus Above") { WorkspaceManager.shared.focusWindowAbove() }
                            Button("Focus Down") { WorkspaceManager.shared.focusWindowDown() }
                            Button("Cycle") { WorkspaceManager.shared.cycleNextWindowOrTab() }
                            Button("Move Col Left") { WorkspaceManager.shared.moveColumnLeft() }
                            Button("Move Col Right") { WorkspaceManager.shared.moveColumnRight() }
                            Button("Toggle Full Width") { WorkspaceManager.shared.toggleFullWidthColumn() }
                            Button("Close Window", role: .destructive) { WorkspaceManager.shared.closeActiveWindow() }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Motion & Physics

    private var motionPane: some View {
        Form {
            Section("Scroll Smoothness Dial") {
                SmoothScrollWheelView(smoothness: $settings.scrollSmoothness)
                    .padding(.vertical, 6)

                HStack {
                    Text("Fine Adjustment")
                    Slider(value: $settings.scrollSmoothness, in: 0.05...1.0, step: 0.05)
                    Stepper(
                        "",
                        value: $settings.scrollSmoothness,
                        in: 0.05...1.0,
                        step: 0.05
                    )
                    .labelsHidden()
                }
            }

            Section("Interactive Trackpad Test Track") {
                ScrollView(.horizontal, showsIndicators: true) {
                    HStack(spacing: max(4, settings.windowGap)) {
                        ForEach(1...8, id: \.self) { index in
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.accentColor.opacity(0.14))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Color.accentColor.opacity(0.35), lineWidth: 1)
                                )
                                .overlay(
                                    Text("App \(index)")
                                        .font(.caption.weight(.semibold))
                                )
                                .frame(width: 84, height: 52)
                        }
                    }
                    .padding(8)
                }
                .frame(height: 74)
                .background(Color.settingsWell, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            Section("Deceleration & Friction") {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Scroll Deceleration")
                        Spacer()
                        Text(String(format: "%.3f", settings.scrollDeceleration))
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $settings.scrollDeceleration, in: 0.88...0.995, step: 0.005)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Scroll Sensitivity")
                        Spacer()
                        Text(String(format: "%.2f×", settings.scrollSensitivity))
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $settings.scrollSensitivity, in: 0.5...2.5, step: 0.1)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Animation Duration")
                        Spacer()
                        Text(String(format: "%.2fs", settings.animationDuration))
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $settings.animationDuration, in: 0.08...0.45, step: 0.02)
                }
            }

            Section("Inertial, Momentum & Kinetic") {
                Toggle("Inertial Scrolling", isOn: $settings.inertialScrolling)
                    .toggleStyle(.checkbox)
                Toggle("Momentum Coasting", isOn: $settings.momentumScrolling)
                    .toggleStyle(.checkbox)

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Momentum Multiplier")
                        Spacer()
                        Text(String(format: "%.2f×", settings.momentumMultiplier))
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $settings.momentumMultiplier, in: 0.5...2.5, step: 0.1)
                }

                Picker("Kinetic Scrolling Profile", selection: $settings.kineticScrollingProfile) {
                    ForEach(KineticScrollingProfile.allCases, id: \.self) { profile in
                        Text(profile.rawValue).tag(profile)
                    }
                }
                .pickerStyle(.segmented)

                Toggle("Smooth Scrolling Enabled", isOn: $settings.smoothScrollingEnabled)
                    .toggleStyle(.checkbox)
            }

            Section("Gestures & Snapping") {
                Toggle("Enable Transitions", isOn: $settings.enableTransitions)
                    .toggleStyle(.checkbox)
                Toggle("Freeform Scroll (No Column Snapping)", isOn: $settings.freeformScroll)
                    .toggleStyle(.checkbox)
                if !settings.freeformScroll {
                    Toggle("Snap to Nearest Column on Settle", isOn: $settings.snapToColumn)
                        .toggleStyle(.checkbox)
                }
                Toggle("Freeze Coasting on Touch Release", isOn: $settings.freezeOnRelease)
                    .toggleStyle(.checkbox)
                Toggle("Trackpad Natural Scroll Direction", isOn: $settings.trackpadNaturalScroll)
                    .toggleStyle(.checkbox)

                Picker("Scroll Trigger Mode", selection: $settings.scrollTriggerMode) {
                    ForEach(ScrollTriggerMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.menu)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Visuals & HUD

    private var appearancePane: some View {
        Form {
            Section("HUD Instrument & Focus") {
                Toggle("Show Minimap HUD", isOn: $settings.showMinimapHUD)
                    .toggleStyle(.checkbox)

                if settings.showMinimapHUD {
                    Picker("HUD Instrument Style", selection: $settings.hudStyle) {
                        ForEach(MinimapHUDStyle.allCases, id: \.self) { style in
                            Text(style.rawValue).tag(style)
                        }
                    }
                    .pickerStyle(.menu)

                    Text(settings.hudStyle.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Toggle("Keep HUD Always Visible", isOn: $settings.hudAlwaysVisible)
                        .toggleStyle(.checkbox)
                }

                Toggle("Show Active Window Focus Border", isOn: $settings.showFocusBorder)
                    .toggleStyle(.checkbox)
                Toggle("Dim Unfocused Windows", isOn: $settings.dimUnfocusedWindows)
                    .toggleStyle(.checkbox)
            }

            Section("Pointer & Window Behavior") {
                Toggle("Drag Window Titlebar to Reorder Strip", isOn: $settings.dragToReorder)
                    .toggleStyle(.checkbox)
                Toggle("Warp Mouse to Focused Window", isOn: $settings.mouseFollowsFocus)
                    .toggleStyle(.checkbox)
                Toggle("Focus Follows Mouse", isOn: $settings.focusFollowsMouse)
                    .toggleStyle(.checkbox)
                Toggle("Float Small Utility Windows Automatically", isOn: $settings.floatSmallWindows)
                    .toggleStyle(.checkbox)
            }

            Section("Endless Loop & Audio") {
                Toggle("Endless Loop Mode", isOn: $settings.loopMode)
                    .toggleStyle(.checkbox)
                Toggle("Loop Seam Audio Cue", isOn: $settings.loopSeamSoundEnabled)
                    .toggleStyle(.checkbox)
                Toggle("HUD Tactile Sound Effects", isOn: $settings.hudSoundEnabled)
                    .toggleStyle(.checkbox)

                if settings.hudSoundEnabled {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("HUD Sound Volume")
                            Spacer()
                            Text("\(Int(settings.hudSoundVolume * 100))%")
                                .font(.body.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $settings.hudSoundVolume, in: 0.05...1.0, step: 0.05)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Shortcuts

    private var shortcutsPane: some View {
        let bindings = settings.shortcutBindings.filter { binding in
            guard !shortcutFilter.isEmpty else { return true }
            let q = shortcutFilter.lowercased()
            return binding.action.rawValue.lowercased().contains(q)
                || ShortcutCatalog.group(for: binding.action).rawValue.lowercased().contains(q)
                || binding.chords.contains { $0.displayString.lowercased().contains(q) }
        }
        let grouped: [(category: ShortcutGroupID, items: [ShortcutBinding])] = ShortcutGroupID.allCases.compactMap { category in
            let items = bindings.filter { ShortcutCatalog.group(for: $0.action) == category }
            return items.isEmpty ? nil : (category: category, items: items)
        }

        return Form {
            Section {
                Toggle(isOn: $settings.useLegacyOptionShortcuts) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Enable Legacy Option+Arrow Shortcuts")
                        Text("Register classic Option-based navigation alongside Control+Option+Command bindings.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.checkbox)

                TextField("Filter shortcuts...", text: $shortcutFilter)
                    .textFieldStyle(.roundedBorder)
            }

            ForEach(grouped, id: \.category) { group in
                Section(group.category.rawValue) {
                    ForEach(group.items) { binding in
                        HStack {
                            Text(binding.action.rawValue)
                            Spacer()
                            if binding.chords.isEmpty {
                                Text("Unbound")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            } else {
                                HStack(spacing: 4) {
                                    ForEach(binding.chords, id: \.self) { chord in
                                        KeyCap(chord.displayString)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Rules

    private var rulesPane: some View {
        VStack(spacing: 0) {
            List(selection: $selectedBundleID) {
                Section("Excluded Applications (Floating / Ignored by Strip)") {
                    if settings.excludedBundleIdentifiers.isEmpty {
                        Text("No excluded bundle identifiers configured.")
                            .foregroundStyle(.secondary)
                            .font(.caption)
                    } else {
                        ForEach(settings.excludedBundleIdentifiers, id: \.self) { bundleID in
                            HStack(spacing: 10) {
                                Image(systemName: "app.dashed")
                                    .foregroundStyle(.secondary)
                                Text(bundleID)
                                    .font(.body.monospaced())
                                Spacer()
                            }
                            .tag(bundleID)
                        }
                        .onDelete { indexSet in
                            settings.excludedBundleIdentifiers.remove(atOffsets: indexSet)
                        }
                    }
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))

            Divider()

            HStack(spacing: 8) {
                Button {
                    pickApplicationBundle()
                } label: {
                    Image(systemName: "plus")
                }
                .help("Choose an application to exclude")

                Button {
                    if let selected = selectedBundleID {
                        settings.excludedBundleIdentifiers.removeAll { $0 == selected }
                        selectedBundleID = nil
                    }
                } label: {
                    Image(systemName: "minus")
                }
                .disabled(selectedBundleID == nil)
                .help("Remove selected bundle identifier")

                Button("Enter Bundle ID...") {
                    manualBundleID = ""
                    showAddBundleSheet = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                Text("\(settings.excludedBundleIdentifiers.count) excluded")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.bar)
        }
        .sheet(isPresented: $showAddBundleSheet) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Exclude Bundle Identifier")
                    .font(.headline)
                TextField("e.g. com.apple.SystemProfiler", text: $manualBundleID)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 300)
                HStack {
                    Spacer()
                    Button("Cancel") { showAddBundleSheet = false }
                    Button("Add") {
                        let trimmed = manualBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty && !settings.excludedBundleIdentifiers.contains(trimmed) {
                            settings.excludedBundleIdentifiers.append(trimmed)
                        }
                        showAddBundleSheet = false
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(manualBundleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Diagnostics

    private var diagnosticsPane: some View {
        Form {
            Section("Diagnostic Report") {
                HStack {
                    Button {
                        let dump = WorkspaceManager.shared.dumpAllWindows()
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(dump, forType: .string)
                        diagnosticStatusMessage = "Diagnostic dump copied to clipboard."
                    } label: {
                        Label("Export Full Diagnostic Dump", systemImage: "doc.on.clipboard")
                    }
                    .buttonStyle(.borderedProminent)

                    if let msg = diagnosticStatusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Permissions & Recovery") {
                Button {
                    permissions.repairStaleTCCEntry()
                    diagnosticStatusMessage = "Requested TCC accessibility reset."
                } label: {
                    Label("Repair Accessibility Permissions (tccutil reset)", systemImage: "wrench.and.screwdriver")
                }
                .buttonStyle(.bordered)
            }

            Section("Factory Reset") {
                Button(role: .destructive) {
                    showResetConfirmation = true
                } label: {
                    Label("Reset All Settings to Factory Defaults", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.bordered)
            }
        }
        .formStyle(.grouped)
        .confirmationDialog(
            "Reset all Iume settings to factory defaults?",
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("Reset All Settings", role: .destructive) {
                settings.resetToFactoryDefaults()
                diagnosticStatusMessage = "All settings reset to factory defaults."
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This restores spacing, physics, HUD style, shortcuts, and rules to their defaults.")
        }
    }

    // MARK: - Helpers

    private func pickApplicationBundle() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK, let url = panel.url,
           let bundle = Bundle(url: url),
           let id = bundle.bundleIdentifier,
           !settings.excludedBundleIdentifiers.contains(id) {
            settings.excludedBundleIdentifiers.append(id)
        }
    }

    private func nearestPreset(_ value: Double, in presets: [Double]) -> Double {
        presets.min(by: { abs($0 - value) < abs($1 - value) }) ?? value
    }

    private func centerModeDescription(_ mode: CenterMode) -> String {
        switch mode {
        case .never:
            return "Focused columns only scroll into view when they cross screen edges."
        case .onOverflow:
            return "Centers the focused column whenever the strip is wider than the display."
        case .always:
            return "Always centers the active column in the middle of the display."
        }
    }
}

// MARK: - Live Strip Preview Mini Canvas

struct LiveStripPreviewView: View {
    let windowGap: Double
    let edgeMargins: EdgeMargins
    let columnRatio: Double
    let centerMode: CenterMode

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let padL = max(0, min(16, CGFloat(edgeMargins.left) * 0.4))
            let padR = max(0, min(16, CGFloat(edgeMargins.right) * 0.4))
            let gap = max(0, min(18, CGFloat(windowGap) * 0.5))
            let usable = max(60, w - padL - padR)
            let colW = max(32, floor((usable - gap) * CGFloat(columnRatio)))
            let centerShift: CGFloat = (centerMode == .always || centerMode == .onOverflow)
                ? max(0, (usable - colW) / 2 - padL) * 0.45
                : 0

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(nsColor: .windowBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                    )

                HStack(spacing: gap) {
                    previewWindowCard(title: "Code", color: Color.blue, isFocused: true)
                        .frame(width: colW)
                    previewWindowCard(title: "Browser", color: Color.purple, isFocused: false)
                        .frame(width: colW)
                    previewWindowCard(title: "Terminal", color: Color.teal, isFocused: false)
                        .frame(width: colW)
                }
                .offset(x: centerShift)
                .padding(.leading, padL)
                .padding(.trailing, padR)
                .padding(.vertical, 8)
                .clipped()
            }
        }
    }

    private func previewWindowCard(title: String, color: Color, isFocused: Bool) -> some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(color.opacity(isFocused ? 0.85 : 0.45))
            .overlay(
                VStack(spacing: 2) {
                    HStack(spacing: 3) {
                        Circle().fill(Color.red.opacity(0.7)).frame(width: 4, height: 4)
                        Circle().fill(Color.yellow.opacity(0.7)).frame(width: 4, height: 4)
                        Circle().fill(Color.green.opacity(0.7)).frame(width: 4, height: 4)
                        Spacer()
                    }
                    .padding(.horizontal, 5)
                    .padding(.top, 4)

                    Spacer()
                    Text(title)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(isFocused ? Color.white.opacity(0.6) : Color.clear, lineWidth: 1.5)
            )
            .shadow(color: Color.black.opacity(isFocused ? 0.25 : 0.08), radius: 3, x: 0, y: 1)
    }
}

// MARK: - Rotary Smoothness Wheel

public struct SmoothScrollWheelView: View {
    @Binding var smoothness: Double

    private var angleDegrees: Double {
        let clamped = min(max(smoothness, 0.05), 1.0)
        return -135.0 + (clamped * 270.0)
    }

    public init(smoothness: Binding<Double>) {
        self._smoothness = smoothness
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 24) {
                ZStack {
                    Circle()
                        .stroke(
                            AngularGradient(
                                colors: [
                                    Color.blue.opacity(0.4),
                                    Color.cyan,
                                    Color.accentColor,
                                    Color.purple,
                                    Color.blue.opacity(0.4)
                                ],
                                center: .center,
                                startAngle: .degrees(-145),
                                endAngle: .degrees(145)
                            ),
                            lineWidth: 5
                        )
                        .frame(width: 90, height: 90)
                        .shadow(color: Color.accentColor.opacity(0.28), radius: 6, x: 0, y: 0)

                    ForEach(0..<13) { tick in
                        let tickAngle = -135.0 + (Double(tick) / 12.0) * 270.0
                        Rectangle()
                            .fill(Color.secondary.opacity(0.45))
                            .frame(width: 1.5, height: tick % 3 == 0 ? 6 : 3)
                            .offset(y: -49)
                            .rotationEffect(.degrees(tickAngle))
                    }

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(nsColor: .controlBackgroundColor),
                                    Color(nsColor: .windowBackgroundColor).opacity(0.95)
                                ],
                                center: .center,
                                startRadius: 4,
                                endRadius: 44
                            )
                        )
                        .frame(width: 76, height: 76)
                        .shadow(color: Color.black.opacity(0.2), radius: 4, x: 0, y: 2)

                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: 3.5, height: 22)
                        .offset(y: -20)
                        .rotationEffect(.degrees(angleDegrees))

                    VStack(spacing: 1) {
                        Text("\(Int(smoothness * 100))%")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                            .monospacedDigit()
                        Text("Smooth")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)
                    }
                }
                .contentShape(Circle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let center = CGPoint(x: 45, y: 45)
                            let dx = value.location.x - center.x
                            let dy = value.location.y - center.y
                            let rad = atan2(dy, dx)
                            var deg = rad * 180.0 / .pi + 90.0
                            if deg < 0 { deg += 360.0 }

                            let normalized: Double
                            if deg >= 225 {
                                normalized = (deg - 225) / 270.0
                            } else if deg <= 135 {
                                normalized = (deg + 135) / 270.0
                            } else {
                                return
                            }
                            smoothness = min(max(normalized, 0.05), 1.0)
                        }
                )

                VStack(alignment: .leading, spacing: 5) {
                    Label(feelingTitle, systemImage: feelingSymbol)
                        .font(.headline)

                    Text(feelingSubtext)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 8) {
                        telemetryBadge(title: "Settle", val: "\(Int(max(60, 60 + smoothness * 220)))ms")
                        telemetryBadge(title: "Damping", val: String(format: "%.2f", max(0.82, 0.96 - smoothness * 0.10)))
                    }
                    .padding(.top, 2)
                }
            }

            Picker("Smoothness Presets", selection: Binding(
                get: { [0.25, 0.50, 0.75, 1.0].min(by: { abs($0 - smoothness) < abs($1 - smoothness) }) ?? 0.50 },
                set: { newVal in
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        smoothness = newVal
                    }
                }
            )) {
                Text("Snappy (25%)").tag(0.25)
                Text("Balanced (50%)").tag(0.50)
                Text("Silky (75%)").tag(0.75)
                Text("Liquid (100%)").tag(1.0)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    private func telemetryBadge(title: String, val: String) -> some View {
        HStack(spacing: 3) {
            Text(title + ":")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(val)
                .font(.caption2.monospaced().bold())
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }

    private var feelingSymbol: String {
        if smoothness <= 0.30 { return "bolt.fill" }
        if smoothness <= 0.60 { return "scalemass" }
        if smoothness <= 0.85 { return "sparkles" }
        return "water.waves"
    }

    private var feelingTitle: String {
        if smoothness <= 0.30 { return "Crisp & Instant Snap" }
        if smoothness <= 0.60 { return "Balanced Fluid Motion" }
        if smoothness <= 0.85 { return "Harmonic Gliding" }
        return "Ultra Liquid Motion"
    }

    private var feelingSubtext: String {
        if smoothness <= 0.30 {
            return "Crisp wheel snap with minimal coasting; the strip stops immediately when fingers lift."
        } else if smoothness <= 0.60 {
            return "Natural macOS trackpad physics with crisp column latching."
        } else if smoothness <= 0.85 {
            return "Harmonic wheel and settle interpolation with cushioned, jitter-free coasting."
        } else {
            return "Maximum inertial coasting with elastic boundary resistance."
        }
    }
}
