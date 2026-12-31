import AppKit
import SwiftUI

// MARK: - Transiently Key-Capable Non-Activating Panel

/// Floating panel that stays non-activating during normal tab clicks/drags,
/// and transiently allows key focus only while an inline rename TextField is active.
private final class WorkspaceTabBarPanel: NSPanel {
    var allowKeyFocus: Bool = false

    override var canBecomeKey: Bool { allowKeyFocus }
    override var canBecomeMain: Bool { false }
}

// MARK: - App Icon Cache

@MainActor
private enum WorkspaceTabIconCache {
    private static var cache: [String: NSImage] = [:]

    static func icon(for bundleIdentifier: String, pid: pid_t) -> NSImage? {
        let key = bundleIdentifier.isEmpty ? "pid:\(pid)" : bundleIdentifier
        if let cached = cache[key] {
            return cached
        }
        if !bundleIdentifier.isEmpty,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            let image = NSWorkspace.shared.icon(forFile: url.path)
            image.size = NSSize(width: 16, height: 16)
            cache[key] = image
            return image
        }
        if let app = NSRunningApplication(processIdentifier: pid), let icon = app.icon {
            let copy = icon.copy() as? NSImage ?? icon
            copy.size = NSSize(width: 16, height: 16)
            cache[key] = copy
            return copy
        }
        return nil
    }
}

private struct WorkspaceTabIconView: View {
    let bundleIdentifier: String
    let pid: pid_t
    var size: CGFloat = 13

    var body: some View {
        Group {
            if let image = WorkspaceTabIconCache.icon(for: bundleIdentifier, pid: pid) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: "macwindow")
                    .font(.system(size: size - 2, weight: .medium))
                    .foregroundColor(.secondary)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Middle-Click Overlay

private final class MiddleClickNSView: NSView {
    var onMiddleClick: (() -> Void)?

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let event = NSApp.currentEvent,
              (event.type == .otherMouseDown || event.type == .otherMouseUp),
              event.buttonNumber == 2 else {
            return nil
        }
        return super.hitTest(point)
    }

    override func otherMouseDown(with event: NSEvent) {
        if event.buttonNumber != 2 {
            super.otherMouseDown(with: event)
        }
    }

    override func otherMouseUp(with event: NSEvent) {
        if event.buttonNumber == 2 {
            let loc = convert(event.locationInWindow, from: nil)
            guard bounds.contains(loc) else { return }
            if SettingsStore.shared.tabMiddleClickToClose {
                onMiddleClick?()
            }
        } else {
            super.otherMouseUp(with: event)
        }
    }
}

private struct MiddleClickCatcher: NSViewRepresentable {
    let onMiddleClick: () -> Void

    func makeNSView(context: Context) -> MiddleClickNSView {
        let view = MiddleClickNSView()
        view.onMiddleClick = onMiddleClick
        return view
    }

    func updateNSView(_ nsView: MiddleClickNSView, context: Context) {
        nsView.onMiddleClick = onMiddleClick
    }
}

// MARK: - View Model

@MainActor
final class WorkspaceTabBarViewModel: ObservableObject {
    @Published var columns: [WindowColumn] = []
    @Published var windows: [WindowId: ManagedWindow] = [:]
    @Published var focusedColumnIndex: Int = 0

    @Published var editingTabId: WindowId?
    @Published var editingGroupId: UUID?
    @Published var editingDraftText: String = ""

    var onKeyFocusChanged: ((Bool) -> Void)?

    func update(
        columns: [WindowColumn],
        windows: [WindowId: ManagedWindow],
        focusedColumnIndex: Int
    ) {
        if self.columns != columns {
            self.columns = columns
        }
        if self.windows != windows {
            self.windows = windows
        }
        if self.focusedColumnIndex != focusedColumnIndex {
            self.focusedColumnIndex = focusedColumnIndex
        }
    }

    var focusedColumnId: UUID? {
        guard columns.indices.contains(focusedColumnIndex) else { return nil }
        return columns[focusedColumnIndex].id
    }

    func effectiveTabTitle(for window: ManagedWindow, in column: WindowColumn) -> String {
        if let custom = column.customTabTitles[window.id],
           !custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return custom
        }
        return window.title.isEmpty ? window.appName : window.title
    }

    func effectiveGroupName(for column: WindowColumn) -> String {
        if let custom = column.customGroupName,
           !custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return custom
        }
        return "Group"
    }

    func otherGroups(excluding columnId: UUID) -> [(id: UUID, name: String, colorHex: String?)] {
        columns.compactMap { col in
            guard col.id != columnId, (col.isTabGroup || col.customGroupName != nil) else { return nil }
            return (col.id, effectiveGroupName(for: col), col.customColorHex)
        }
    }

    func beginTabRename(windowId: WindowId) {
        guard let column = columns.first(where: { $0.windowIds.contains(windowId) }),
              !column.isCollapsed,
              let window = windows[windowId] else { return }
        editingGroupId = nil
        editingTabId = windowId
        editingDraftText = effectiveTabTitle(for: window, in: column)
        onKeyFocusChanged?(true)
    }

    func beginGroupRename(columnId: UUID) {
        guard let column = columns.first(where: { $0.id == columnId }) else { return }
        editingTabId = nil
        editingGroupId = columnId
        editingDraftText = column.customGroupName ?? ""
        onKeyFocusChanged?(true)
    }

    func endEditing() {
        editingTabId = nil
        editingGroupId = nil
        editingDraftText = ""
        onKeyFocusChanged?(false)
    }
}

// MARK: - Top-Level Workspace Tab Bar Controller

@MainActor
public final class WorkspaceTabBarController {
    public static let shared = WorkspaceTabBarController()

    // Callbacks
    public var onSelectTab: ((WindowId, UUID) -> Void)?
    public var onCloseTab: ((WindowId, UUID) -> Void)?
    public var onCloseOtherTabs: ((WindowId, UUID) -> Void)?
    public var onAddNewTab: (() -> Void)?
    public var onDuplicateTab: ((WindowId, UUID) -> Void)?
    public var onReorderTab: ((WindowId, UUID, Int) -> Void)?
    public var onMoveTabToGroup: ((WindowId, UUID, UUID, Int) -> Void)?
    public var onExtractTab: ((WindowId, UUID) -> Void)?
    public var onCreateGroup: ((WindowId, UUID) -> Void)?
    public var onUngroupAll: ((UUID) -> Void)?
    public var onRenameTab: ((WindowId, UUID, String) -> Void)?
    public var onSetTabColor: ((WindowId, UUID, String?) -> Void)?
    public var onRenameGroup: ((UUID, String) -> Void)?
    public var onSetGroupColor: ((UUID, String?) -> Void)?
    public var onToggleCollapseGroup: ((UUID) -> Void)?

    private var panels: [CGDirectDisplayID: WorkspaceTabBarPanel] = [:]
    private var models: [CGDirectDisplayID: WorkspaceTabBarViewModel] = [:]
    private var hostingViews: [CGDirectDisplayID: NSHostingView<WorkspaceTabBarView>] = [:]

    public init() {}

    public func update(
        displayId: CGDirectDisplayID,
        visibleFrame: CGRect,
        columns: [WindowColumn],
        windows: [WindowId: ManagedWindow],
        focusedColumnIndex: Int
    ) {
        let barHeight = PureStripLayoutEngine.workspaceTabBarHeight
        let primaryScreenHeight = NSScreen.screens.first?.frame.height ?? visibleFrame.maxY
        let barFrame = CGRect(
            x: visibleFrame.minX,
            y: primaryScreenHeight - (visibleFrame.minY + barHeight),
            width: max(1, visibleFrame.width),
            height: barHeight
        )

        let model = getOrCreateModel(for: displayId)
        model.update(columns: columns, windows: windows, focusedColumnIndex: focusedColumnIndex)

        let panel = getOrCreatePanel(for: displayId, model: model)
        panel.ignoresMouseEvents = false

        if abs(panel.frame.minX - barFrame.minX) > 0.25 ||
            abs(panel.frame.minY - barFrame.minY) > 0.25 ||
            abs(panel.frame.width - barFrame.width) > 0.25 ||
            abs(panel.frame.height - barFrame.height) > 0.25 {
            panel.setFrame(barFrame, display: false)
        }
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    public func hide(for displayId: CGDirectDisplayID) {
        if let panel = panels.removeValue(forKey: displayId) {
            panel.allowKeyFocus = false
            panel.orderOut(nil)
        }
        models.removeValue(forKey: displayId)
        hostingViews.removeValue(forKey: displayId)
    }

    public func hideAll() {
        for (_, panel) in panels {
            panel.allowKeyFocus = false
            if panel.isVisible {
                panel.orderOut(nil)
            }
        }
        panels.removeAll()
        models.removeAll()
        hostingViews.removeAll()
    }

    public func beginInlineRename(windowId: WindowId) {
        for (_, model) in models {
            if model.columns.contains(where: { $0.windowIds.contains(windowId) }) {
                model.beginTabRename(windowId: windowId)
                return
            }
        }
    }

    public func beginInlineGroupRename(columnId: UUID) {
        for (_, model) in models {
            if model.columns.contains(where: { $0.id == columnId }) {
                model.beginGroupRename(columnId: columnId)
                return
            }
        }
    }

    private func setKeyFocusEnabled(_ enabled: Bool, for displayId: CGDirectDisplayID) {
        guard let panel = panels[displayId] else { return }
        panel.allowKeyFocus = enabled
        if enabled {
            panel.makeKeyAndOrderFront(nil)
        } else if panel.isKeyWindow {
            panel.resignKey()
        }
    }

    private func getOrCreateModel(for displayId: CGDirectDisplayID) -> WorkspaceTabBarViewModel {
        if let existing = models[displayId] { return existing }
        let model = WorkspaceTabBarViewModel()
        model.onKeyFocusChanged = { [weak self] enabled in
            self?.setKeyFocusEnabled(enabled, for: displayId)
        }
        models[displayId] = model
        return model
    }

    private func getOrCreatePanel(
        for displayId: CGDirectDisplayID,
        model: WorkspaceTabBarViewModel
    ) -> WorkspaceTabBarPanel {
        if let existing = panels[displayId] { return existing }

        let panel = WorkspaceTabBarPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .floating
        panel.hasShadow = false
        panel.isMovable = false
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let rootView = WorkspaceTabBarView(
            model: model,
            onSelectTab: { [weak self] winId, colId in self?.onSelectTab?(winId, colId) },
            onCloseTab: { [weak self] winId, colId in self?.onCloseTab?(winId, colId) },
            onCloseOtherTabs: { [weak self] winId, colId in self?.onCloseOtherTabs?(winId, colId) },
            onAddNewTab: { [weak self] in self?.onAddNewTab?() },
            onDuplicateTab: { [weak self] winId, colId in self?.onDuplicateTab?(winId, colId) },
            onReorderTab: { [weak self] winId, colId, idx in self?.onReorderTab?(winId, colId, idx) },
            onMoveTabToGroup: { [weak self] winId, fromColId, toColId, idx in
                self?.onMoveTabToGroup?(winId, fromColId, toColId, idx)
            },
            onExtractTab: { [weak self] winId, colId in self?.onExtractTab?(winId, colId) },
            onCreateGroup: { [weak self] winId, colId in self?.onCreateGroup?(winId, colId) },
            onUngroupAll: { [weak self] colId in self?.onUngroupAll?(colId) },
            onRenameTab: { [weak self] winId, colId, title in self?.onRenameTab?(winId, colId, title) },
            onSetTabColor: { [weak self] winId, colId, hex in self?.onSetTabColor?(winId, colId, hex) },
            onRenameGroup: { [weak self] colId, name in self?.onRenameGroup?(colId, name) },
            onSetGroupColor: { [weak self] colId, hex in self?.onSetGroupColor?(colId, hex) },
            onToggleCollapseGroup: { [weak self] colId in self?.onToggleCollapseGroup?(colId) }
        )

        let hosting = NSHostingView(rootView: rootView)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hosting
        panels[displayId] = panel
        hostingViews[displayId] = hosting
        return panel
    }
}

// MARK: - Geometry Preference Keys

private struct WorkspaceTabFrameKey: PreferenceKey {
    static let defaultValue: [WindowId: CGRect] = [:]
    static func reduce(value: inout [WindowId: CGRect], nextValue: () -> [WindowId: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

private struct WorkspaceGroupFrameKey: PreferenceKey {
    static let defaultValue: [UUID: CGRect] = [:]
    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

// MARK: - SwiftUI View

private struct WorkspaceTabBarView: View {
    @ObservedObject var model: WorkspaceTabBarViewModel
    @ObservedObject private var settings = SettingsStore.shared

    let onSelectTab: (WindowId, UUID) -> Void
    let onCloseTab: (WindowId, UUID) -> Void
    let onCloseOtherTabs: (WindowId, UUID) -> Void
    let onAddNewTab: () -> Void
    let onDuplicateTab: (WindowId, UUID) -> Void
    let onReorderTab: (WindowId, UUID, Int) -> Void
    let onMoveTabToGroup: (WindowId, UUID, UUID, Int) -> Void
    let onExtractTab: (WindowId, UUID) -> Void
    let onCreateGroup: (WindowId, UUID) -> Void
    let onUngroupAll: (UUID) -> Void
    let onRenameTab: (WindowId, UUID, String) -> Void
    let onSetTabColor: (WindowId, UUID, String?) -> Void
    let onRenameGroup: (UUID, String) -> Void
    let onSetGroupColor: (UUID, String?) -> Void
    let onToggleCollapseGroup: (UUID) -> Void

    @State private var hoveredTabId: WindowId?
    @State private var hoveredGroupId: UUID?
    @State private var isAddButtonHovered = false

    // Drag state
    @State private var draggingTab: (windowId: WindowId, columnId: UUID)?
    @State private var tabFrames: [WindowId: CGRect] = [:]
    @State private var groupFrames: [UUID: CGRect] = [:]
    @State private var insertionIndicatorX: CGFloat?
    @State private var targetGroupDropId: UUID?
    @State private var targetDropIndex: Int = 0
    @State private var isExtractIntent: Bool = false

    @FocusState private var focusedField: RenameFocusTarget?

    private enum RenameFocusTarget: Hashable {
        case tab(WindowId)
        case group(UUID)
    }

    private var motion: TabMotionProfile {
        TabMotionProfile(
            isEnabled: settings.tabAnimationsEnabled,
            switchEffect: settings.tabSwitchEffect,
            openCloseEffect: settings.tabOpenCloseEffect,
            speed: settings.tabMotionSpeed,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        )
    }

    var body: some View {
        ZStack(alignment: .leading) {
            HStack(spacing: 6) {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ForEach(model.columns) { column in
                                if column.isTabGroup || column.customGroupName != nil {
                                    groupCluster(column: column)
                                } else if let winId = column.windowIds.first,
                                          let window = model.windows[winId] {
                                    tabPill(
                                        window: window,
                                        column: column,
                                        isInGroup: false
                                    )
                                    .id(winId)
                                }
                            }
                        }
                        .padding(.vertical, 3)
                    }
                    .onChange(of: model.focusedColumnIndex) { _, _ in
                        if let colId = model.focusedColumnId,
                           let col = model.columns.first(where: { $0.id == colId }),
                           let activeWin = col.activeWindowId {
                            withAnimation(motion.switchAnimation) {
                                proxy.scrollTo(activeWin, anchor: .center)
                            }
                        }
                    }
                }

                addButton

                if isExtractIntent {
                    extractBadge
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .padding(.horizontal, 8)
            .frame(height: PureStripLayoutEngine.workspaceTabBarHeight)
            .coordinateSpace(name: "WorkspaceTabBarSpace")
            .onPreferenceChange(WorkspaceTabFrameKey.self) { tabFrames = $0 }
            .onPreferenceChange(WorkspaceGroupFrameKey.self) { groupFrames = $0 }

            if let indicatorX = insertionIndicatorX, !isExtractIntent {
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color.accentColor)
                    .frame(width: 2, height: 22)
                    .shadow(color: Color.accentColor.opacity(0.6), radius: 3)
                    .position(x: indicatorX, y: PureStripLayoutEngine.workspaceTabBarHeight / 2)
                    .allowsHitTesting(false)
            }
        }
        .background(
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Rectangle().fill(Color.black.opacity(0.28))
            }
        )
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.14))
                .frame(height: 0.5)
        }
        .onChange(of: model.editingTabId) { _, newId in
            if let newId {
                DispatchQueue.main.async {
                    focusedField = .tab(newId)
                }
            } else if case .tab = focusedField {
                focusedField = nil
            }
        }
        .onChange(of: model.editingGroupId) { _, newId in
            if let newId {
                DispatchQueue.main.async {
                    focusedField = .group(newId)
                }
            } else if case .group = focusedField {
                focusedField = nil
            }
        }
        .onChange(of: focusedField) { oldValue, newValue in
            if oldValue != nil, newValue == nil,
               (model.editingTabId != nil || model.editingGroupId != nil) {
                model.endEditing()
            }
        }
    }

    // MARK: - Group Cluster

    @ViewBuilder
    private func groupCluster(column: WindowColumn) -> some View {
        let groupAccent = Color(hex: column.customColorHex) ?? Color.accentColor
        let isTargeted = targetGroupDropId == column.id
        let isGroupHovered = hoveredGroupId == column.id
        let memberWindows = column.windowIds.compactMap { model.windows[$0] }

        HStack(spacing: 4) {
            groupHeaderChip(column: column, groupAccent: groupAccent, isHovered: isGroupHovered)

            if !column.isCollapsed {
                HStack(spacing: 3) {
                    ForEach(memberWindows) { window in
                        tabPill(window: window, column: column, isInGroup: true)
                            .id(window.id)
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .leading)))
            }
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 2.5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(groupAccent.opacity(isTargeted ? 0.22 : 0.11))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(
                    isTargeted ? groupAccent.opacity(0.85) : groupAccent.opacity(0.32),
                    lineWidth: isTargeted ? 1.25 : 0.6
                )
        )
        .background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: WorkspaceGroupFrameKey.self,
                    value: [column.id: geo.frame(in: .named("WorkspaceTabBarSpace"))]
                )
            }
        )
        .animation(motion.quickAnimation, value: column.isCollapsed)
        .animation(motion.quickAnimation, value: isTargeted)
    }

    @ViewBuilder
    private func groupHeaderChip(column: WindowColumn, groupAccent: Color, isHovered: Bool) -> some View {
        let isEditing = model.editingGroupId == column.id

        HStack(spacing: 5) {
            Circle()
                .fill(groupAccent)
                .frame(width: 7, height: 7)

            if isEditing {
                TextField("Group", text: $model.editingDraftText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(minWidth: 48, maxWidth: 110)
                    .focused($focusedField, equals: .group(column.id))
                    .onSubmit {
                        let trimmed = model.editingDraftText.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            onRenameGroup(column.id, trimmed)
                        }
                        model.endEditing()
                    }
                    .onKeyPress(.escape) {
                        model.endEditing()
                        return .handled
                    }
            } else {
                Text(model.effectiveGroupName(for: column))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: 140, alignment: .leading)
            }

            if column.isCollapsed {
                Text("\(column.windowIds.count)")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(groupAccent.opacity(0.35)))
            }

            Image(systemName: column.isCollapsed ? "chevron.right" : "chevron.down")
                .font(.system(size: 8.5, weight: .bold))
                .foregroundColor(.white.opacity(0.65))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.white.opacity(isHovered ? 0.12 : 0.04))
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            hoveredGroupId = hovering ? column.id : (hoveredGroupId == column.id ? nil : hoveredGroupId)
        }
        .onTapGesture(count: 2) {
            model.beginGroupRename(columnId: column.id)
        }
        .onTapGesture(count: 1) {
            onToggleCollapseGroup(column.id)
        }
        .contextMenu {
            groupContextMenu(for: column)
        }
    }

    // MARK: - Tab Pill

    @ViewBuilder
    private func tabPill(window: ManagedWindow, column: WindowColumn, isInGroup: Bool) -> some View {
        let isFocusedColumn = column.id == model.focusedColumnId
        let isActive = isFocusedColumn && column.activeWindowId == window.id
        let isHovered = hoveredTabId == window.id
        let isDragging = draggingTab?.windowId == window.id
        let isEditing = model.editingTabId == window.id
        let tabColorHex = column.customTabColors[window.id]
        let tabColor = Color(hex: tabColorHex)
        let accent = tabColor ?? Color(hex: column.customColorHex) ?? Color.accentColor
        let showClose = (isHovered || isActive) && !isEditing

        HStack(spacing: 6) {
            WorkspaceTabIconView(bundleIdentifier: window.bundleIdentifier, pid: window.pid, size: 13)

            if let tabColor {
                Circle()
                    .fill(tabColor)
                    .frame(width: 5.5, height: 5.5)
            }

            if isEditing {
                TextField("Tab Name", text: $model.editingDraftText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(.white)
                    .frame(minWidth: 70, maxWidth: 140)
                    .focused($focusedField, equals: .tab(window.id))
                    .onSubmit {
                        let trimmed = model.editingDraftText.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            onRenameTab(window.id, column.id, trimmed)
                        }
                        model.endEditing()
                    }
                    .onKeyPress(.escape) {
                        model.endEditing()
                        return .handled
                    }
            } else {
                Text(model.effectiveTabTitle(for: window, in: column))
                    .font(.system(size: 11.5, weight: isActive ? .semibold : .medium))
                    .foregroundColor(isActive ? .white : .white.opacity(isHovered ? 0.92 : 0.72))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 0)

            if showClose {
                Button {
                    onCloseTab(window.id, column.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.white.opacity(0.75))
                        .frame(width: 15, height: 15)
                        .background(
                            Circle()
                                .fill(Color.white.opacity(isHovered ? 0.14 : 0.08))
                        )
                }
                .buttonStyle(.plain)
                .help("Close Tab")
            }
        }
        .padding(.horizontal, 8)
        .frame(minWidth: isInGroup ? 86 : 104, maxWidth: isInGroup ? 160 : 185, minHeight: isInGroup ? 23 : 26, maxHeight: isInGroup ? 23 : 26)
        .background(
            RoundedRectangle(cornerRadius: isInGroup ? 6 : 7, style: .continuous)
                .fill(
                    isActive
                        ? Color.white.opacity(0.16)
                        : (isHovered ? Color.white.opacity(0.09) : Color.white.opacity(0.03))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: isInGroup ? 6 : 7, style: .continuous)
                .stroke(
                    isActive ? Color.white.opacity(0.26) : Color.white.opacity(isHovered ? 0.12 : 0.05),
                    lineWidth: isActive ? 0.75 : 0.5
                )
        )
        .overlay(alignment: .bottom) {
            if isActive {
                Capsule()
                    .fill(accent)
                    .frame(width: 18, height: 2)
                    .padding(.bottom, 1)
            } else if let tabColor {
                Capsule()
                    .fill(tabColor.opacity(0.75))
                    .frame(width: 12, height: 1.5)
                    .padding(.bottom, 1)
            }
        }
        .overlay(
            MiddleClickCatcher {
                onCloseTab(window.id, column.id)
            }
        )
        .background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: WorkspaceTabFrameKey.self,
                    value: [window.id: geo.frame(in: .named("WorkspaceTabBarSpace"))]
                )
            }
        )
        .opacity(isDragging ? 0.55 : 1.0)
        .scaleEffect(isDragging ? 0.96 : 1.0)
        .contentShape(Rectangle())
        .onHover { hovering in
            hoveredTabId = hovering ? window.id : (hoveredTabId == window.id ? nil : hoveredTabId)
        }
        .onTapGesture(count: 2) {
            model.beginTabRename(windowId: window.id)
        }
        .onTapGesture(count: 1) {
            onSelectTab(window.id, column.id)
        }
        .gesture(
            DragGesture(minimumDistance: 5, coordinateSpace: .named("WorkspaceTabBarSpace"))
                .onChanged { value in
                    handleTabDragChanged(
                        windowId: window.id,
                        column: column,
                        isInGroup: isInGroup,
                        value: value
                    )
                }
                .onEnded { value in
                    handleTabDragEnded(
                        windowId: window.id,
                        column: column,
                        isInGroup: isInGroup,
                        value: value
                    )
                }
        )
        .contextMenu {
            tabContextMenu(window: window, column: column, isInGroup: isInGroup)
        }
    }

    // MARK: - Add Button & Extract Badge

    private var addButton: some View {
        Button {
            onAddNewTab()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white.opacity(isAddButtonHovered ? 0.95 : 0.72))
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(isAddButtonHovered ? 0.14 : 0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
                )
        }
        .buttonStyle(.plain)
        .onHover { isAddButtonHovered = $0 }
        .help("New Tab")
    }

    private var extractBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.up.right.square")
                .font(.system(size: 10, weight: .semibold))
            Text("Extract")
                .font(.system(size: 10.5, weight: .semibold))
        }
        .foregroundColor(.orange)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(Color.orange.opacity(0.18))
                .overlay(Capsule().stroke(Color.orange.opacity(0.55), lineWidth: 0.75))
        )
    }

    // MARK: - Context Menus

    @ViewBuilder
    private func tabContextMenu(window: ManagedWindow, column: WindowColumn, isInGroup: Bool) -> some View {
        Button {
            model.beginTabRename(windowId: window.id)
        } label: {
            Label("Rename", systemImage: "pencil")
        }

        Menu {
            ForEach(TabGroupColorPreset.all) { preset in
                Button {
                    onSetTabColor(window.id, column.id, preset.hex)
                } label: {
                    Label(preset.name, systemImage: column.customTabColors[window.id] == preset.hex ? "checkmark.circle.fill" : "circle.fill")
                }
            }
            Divider()
            Button {
                onSetTabColor(window.id, column.id, nil)
            } label: {
                Label("Clear Color", systemImage: "xmark.circle")
            }
        } label: {
            Label("Change Color", systemImage: "paintpalette")
        }

        let otherGroups = model.otherGroups(excluding: column.id)
        if !otherGroups.isEmpty {
            Menu {
                ForEach(otherGroups, id: \.id) { group in
                    Button {
                        let targetCount = model.columns.first(where: { $0.id == group.id })?.windowIds.count ?? 0
                        onMoveTabToGroup(window.id, column.id, group.id, targetCount)
                    } label: {
                        Label(group.name, systemImage: "folder")
                    }
                }
            } label: {
                Label("Move to Group", systemImage: "arrow.right.doc.on.clipboard")
            }
        }

        Button {
            onCreateGroup(window.id, column.id)
        } label: {
            Label("Create Group", systemImage: "rectangle.stack.badge.plus")
        }

        if isInGroup {
            Button {
                onExtractTab(window.id, column.id)
            } label: {
                Label("Ungroup", systemImage: "rectangle.portrait.and.arrow.right")
            }
        }

        Divider()

        Button {
            onDuplicateTab(window.id, column.id)
        } label: {
            Label("Duplicate / Open Another Instance", systemImage: "plus.square.on.square")
        }

        Divider()

        Button(role: .destructive) {
            onCloseTab(window.id, column.id)
        } label: {
            Label("Close Tab", systemImage: "xmark")
        }

        Button {
            onCloseOtherTabs(window.id, column.id)
        } label: {
            Label("Close Other Tabs", systemImage: "xmark.square")
        }
    }

    @ViewBuilder
    private func groupContextMenu(for column: WindowColumn) -> some View {
        Button {
            model.beginGroupRename(columnId: column.id)
        } label: {
            Label("Rename Group", systemImage: "pencil")
        }

        Menu {
            ForEach(TabGroupColorPreset.all) { preset in
                Button {
                    onSetGroupColor(column.id, preset.hex)
                } label: {
                    Label(preset.name, systemImage: column.customColorHex == preset.hex ? "checkmark.circle.fill" : "circle.fill")
                }
            }
            Divider()
            Button {
                onSetGroupColor(column.id, nil)
            } label: {
                Label("Clear", systemImage: "xmark.circle")
            }
        } label: {
            Label("Group Color", systemImage: "paintpalette")
        }

        Button {
            onToggleCollapseGroup(column.id)
        } label: {
            Label(column.isCollapsed ? "Expand Group" : "Collapse Group", systemImage: column.isCollapsed ? "chevron.down" : "chevron.right")
        }

        Divider()

        Button(role: .destructive) {
            onUngroupAll(column.id)
        } label: {
            Label("Ungroup All", systemImage: "rectangle.stack.badge.minus")
        }
    }

    // MARK: - Drag Reorder / Cross-Group / Extract Logic

    private func handleTabDragChanged(
        windowId: WindowId,
        column: WindowColumn,
        isInGroup: Bool,
        value: DragGesture.Value
    ) {
        draggingTab = (windowId, column.id)
        let loc = value.location
        let barHeight = PureStripLayoutEngine.workspaceTabBarHeight

        // Vertical drag outside bar or out of group pill -> extract
        let outsideVertically = abs(value.translation.height) > 26 || loc.y < -6 || loc.y > barHeight + 6
        if isInGroup && outsideVertically {
            isExtractIntent = true
            targetGroupDropId = nil
            insertionIndicatorX = nil
            return
        }

        // Check if dragging over another group's bounds
        if let targetGroup = model.columns.first(where: { col in
            guard col.id != column.id,
                  (col.isTabGroup || col.customGroupName != nil),
                  let frame = groupFrames[col.id] else { return false }
            return loc.x >= frame.minX - 4 && loc.x <= frame.maxX + 4
        }) {
            isExtractIntent = false
            targetGroupDropId = targetGroup.id
            let (idx, indicatorX) = insertionSlot(forX: loc.x, inWindowIds: targetGroup.windowIds, fallbackFrame: groupFrames[targetGroup.id])
            targetDropIndex = idx
            insertionIndicatorX = indicatorX
            return
        }

        // If in a group and dragged horizontally onto empty space outside any group, extract
        if isInGroup,
           let ownGroupFrame = groupFrames[column.id],
           (loc.x < ownGroupFrame.minX - 18 || loc.x > ownGroupFrame.maxX + 18) {
            isExtractIntent = true
            targetGroupDropId = nil
            insertionIndicatorX = nil
            return
        }

        isExtractIntent = false
        targetGroupDropId = nil

        if isInGroup {
            let (idx, indicatorX) = insertionSlot(forX: loc.x, inWindowIds: column.windowIds, fallbackFrame: groupFrames[column.id])
            targetDropIndex = idx
            insertionIndicatorX = indicatorX
        } else {
            // Reordering ungrouped column relative to other columns
            let ungroupedIds = model.columns.compactMap { col -> WindowId? in
                guard !(col.isTabGroup || col.customGroupName != nil) else { return nil }
                return col.windowIds.first
            }
            let (idx, indicatorX) = insertionSlot(forX: loc.x, inWindowIds: ungroupedIds, fallbackFrame: nil)
            targetDropIndex = idx
            insertionIndicatorX = indicatorX
        }
    }

    private func handleTabDragEnded(
        windowId: WindowId,
        column: WindowColumn,
        isInGroup: Bool,
        value: DragGesture.Value
    ) {
        defer {
            draggingTab = nil
            insertionIndicatorX = nil
            targetGroupDropId = nil
            isExtractIntent = false
        }

        if isExtractIntent {
            onExtractTab(windowId, column.id)
            return
        }

        if let targetGroupId = targetGroupDropId, targetGroupId != column.id {
            onMoveTabToGroup(windowId, column.id, targetGroupId, targetDropIndex)
            return
        }

        if isInGroup {
            guard let currentIndex = column.windowIds.firstIndex(of: windowId) else { return }
            let clamped = max(0, min(targetDropIndex, column.windowIds.count - 1))
            let adjusted = targetDropIndex > currentIndex ? min(column.windowIds.count - 1, targetDropIndex - 1) : clamped
            if adjusted != currentIndex {
                onReorderTab(windowId, column.id, adjusted)
            }
        } else {
            let ungroupedColumns = model.columns.filter { !($0.isTabGroup || $0.customGroupName != nil) }
            guard let currentUngroupedIdx = ungroupedColumns.firstIndex(where: { $0.id == column.id }) else { return }
            let targetUngroupedIdx = max(0, min(targetDropIndex, ungroupedColumns.count))
            let adjusted = targetUngroupedIdx > currentUngroupedIdx ? min(ungroupedColumns.count - 1, targetUngroupedIdx - 1) : min(ungroupedColumns.count - 1, targetUngroupedIdx)
            if adjusted != currentUngroupedIdx {
                let targetCol = ungroupedColumns[adjusted]
                if let globalIdx = model.columns.firstIndex(where: { $0.id == targetCol.id }) {
                    onReorderTab(windowId, column.id, globalIdx)
                }
            }
        }
    }

    private func insertionSlot(
        forX x: CGFloat,
        inWindowIds ids: [WindowId],
        fallbackFrame: CGRect?
    ) -> (index: Int, indicatorX: CGFloat?) {
        let frames = ids.compactMap { id -> (WindowId, CGRect)? in
            guard let rect = tabFrames[id] else { return nil }
            return (id, rect)
        }
        guard !frames.isEmpty else {
            return (0, fallbackFrame?.maxX)
        }
        for (idx, (_, rect)) in frames.enumerated() {
            if x < rect.midX {
                return (idx, rect.minX - 2)
            }
        }
        return (frames.count, (frames.last?.1.maxX ?? 0) + 2)
    }
}
