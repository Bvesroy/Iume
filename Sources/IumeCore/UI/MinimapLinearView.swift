import AppKit
import SwiftUI

/// Minimalist horizontal Floating Glass Capsule HUD with interactive, draggable app pills
/// so open windows can be reordered directly from the linear bar.
public struct MinimapLinearView: View {
    @ObservedObject var controller: MinimapHUDController

    nonisolated public static let panelWidth: CGFloat = 420
    nonisolated public static let panelHeight: CGFloat = 76

    public init(controller: MinimapHUDController) {
        self.controller = controller
    }

    private var hoveredIndex: Int? {
        if case .hovering(let c) = controller.interaction { return c }
        return nil
    }

    private var dragState: (column: Int, insertion: Int)? {
        if case .dragging(let c, let i) = controller.interaction { return (c, i) }
        return nil
    }

    private var isIdle: Bool {
        if case .idle = controller.interaction { return true }
        return false
    }

    /// Computes pill frames matching `HUDHostingView.linearColumn(at:)` (`spacing: 4`, `max(24, ...)`,
    /// `padding(.horizontal, 14)` -> `trackWidth = panelWidth - 28`).
    nonisolated public static func pillFrames(
        columns: [DialColumnInfo],
        totalStripWidth: CGFloat,
        trackWidth: CGFloat
    ) -> [CGRect] {
        guard !columns.isEmpty, trackWidth > 0 else { return [] }
        let totalW = max(1.0, totalStripWidth)
        let spacing: CGFloat = 4
        let pillSpace = max(1.0, trackWidth - CGFloat(columns.count) * spacing)
        var cursor: CGFloat = 0
        return columns.map { col in
            let fraction = col.width / totalW
            let pillW = max(24, fraction * pillSpace)
            let frame = CGRect(x: cursor, y: 0, width: pillW, height: 24)
            cursor += pillW + spacing
            return frame
        }
    }

    public var body: some View {
        let st = controller.state
        let totalW = max(1.0, st.totalStripWidth)
        let count = max(1, st.columns.count)
        let drag = dragState
        let actionIndex: Int? = {
            if let hovered = hoveredIndex, st.columns.indices.contains(hovered) { return hovered }
            if st.columns.indices.contains(st.focusedIndex) { return st.focusedIndex }
            return nil
        }()

        ZStack {
            VStack(spacing: 6) {
                // Header Info Line
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 6, height: 6)
                        .shadow(color: Color.accentColor.opacity(0.8), radius: 3)

                    Text(st.activeTitle.isEmpty ? "Strip" : st.activeTitle)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if let drag {
                        Text("Drop at Position \(drag.insertion + 1)")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(Color.accentColor)
                    } else if let idx = actionIndex, st.columns.indices.contains(idx) {
                        let col = st.columns[idx]
                        HUDColumnActionBar(
                            index: idx,
                            totalCount: st.columns.count,
                            title: col.appName.isEmpty ? col.title : col.appName,
                            onFocus: { controller.selectColumn(idx) },
                            onShiftLeft: { controller.shiftColumnLeft(at: idx) },
                            onShiftRight: { controller.shiftColumnRight(at: idx) },
                            onMinimize: { controller.minimizeColumn(at: idx) },
                            onClose: { controller.closeColumn(at: idx) }
                        )
                        .allowsHitTesting(true)
                    } else {
                        Text("Drag pill to reorder • \(min(count, st.focusedIndex + 1))/\(count)")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.68))
                    }
                }
                .padding(.horizontal, 2)

                // Track & Draggable Window Pills
                GeometryReader { geo in
                    let trackWidth = geo.size.width
                    let trackHeight = geo.size.height
                    let geometries = st.columnGeometries
                    let frames = Self.pillFrames(
                        columns: st.columns,
                        totalStripWidth: totalW,
                        trackWidth: trackWidth
                    )
                    let viewport = DialGeometry.viewportRange(
                        offset: st.viewportOffset,
                        visibleWidth: st.visibleWidth,
                        totalStripWidth: totalW
                    )
                    let vpX = max(0, min(trackWidth - 24, CGFloat(viewport.start) * trackWidth))
                    let vpWidth = max(24.0, min(trackWidth - vpX, CGFloat(viewport.end - viewport.start) * trackWidth))

                    ZStack(alignment: .leading) {
                        // Track Background
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(0.08))

                        // Viewport Indicator Box
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.accentColor.opacity(0.18))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(Color.accentColor.opacity(0.85), lineWidth: 1.5)
                            )
                            .frame(width: vpWidth, height: trackHeight)
                            .offset(x: vpX)

                        // Draggable Column Pills with App Icons (aligned 1:1 with HUDHostingView.linearColumn)
                        HStack(spacing: 4) {
                            ForEach(0..<st.columns.count, id: \.self) { idx in
                                let col = st.columns[idx]
                                let isFocused = (idx == st.focusedIndex)
                                let isHovered = (hoveredIndex == idx)
                                let isDragged = (drag?.column == idx)
                                let isDropTarget = (drag?.insertion == idx && drag?.column != idx)
                                let pillW = frames.indices.contains(idx) ? frames[idx].width : 24

                                ZStack {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(
                                            isFocused
                                                ? Color.accentColor.opacity(0.85)
                                                : (isHovered ? Color.white.opacity(0.32) : Color.white.opacity(0.16))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .stroke(
                                                    isDropTarget
                                                        ? Color.white
                                                        : (isFocused ? Color.white.opacity(0.85) : Color.white.opacity(0.18)),
                                                    lineWidth: isDropTarget ? 2.0 : 1.0
                                                )
                                        )

                                    HStack(spacing: 4) {
                                        if let icon = controller.icon(for: col.bundleIdentifier) {
                                            Image(nsImage: icon)
                                                .resizable()
                                                .interpolation(.high)
                                                .frame(width: 14, height: 14)
                                                .clipShape(RoundedRectangle(cornerRadius: 3))
                                        }
                                        if pillW >= 54 {
                                            Text(col.appName)
                                                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                                .foregroundColor(.white)
                                                .lineLimit(1)
                                        }
                                    }
                                    .padding(.horizontal, 4)
                                }
                                .frame(width: pillW, height: trackHeight - 4)
                                .opacity(isDragged ? 0.28 : 1.0)
                                .scaleEffect(isHovered ? 1.04 : 1.0)
                            }
                        }

                        if let drag {
                            let ratio = hudInsertionRatio(
                                for: drag.insertion,
                                draggingIndex: drag.column,
                                geometries: geometries
                            )
                            let markerX = min(trackWidth, max(0, CGFloat(ratio) * trackWidth))
                            insertionMarker(x: markerX, height: trackHeight + 4)
                        }
                    }
                }
                .frame(height: 28)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            if let ghost = dragGhost(dragState: drag) {
                ghost
            }
        }
        .background(
            ZStack {
                VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.black.opacity(0.62))
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.20), lineWidth: 1)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .frame(width: Self.panelWidth, height: Self.panelHeight)
        .opacity(isIdle ? 0.92 : 1.0)
        .animation(.easeOut(duration: 0.22), value: isIdle)
        .animation(.interactiveSpring(response: 0.22, dampingFraction: 0.86), value: st.viewportOffset)
        .animation(.spring(response: 0.28, dampingFraction: 0.84), value: st.focusedIndex)
        .animation(.spring(response: 0.24, dampingFraction: 0.80), value: hoveredIndex)
        .shadow(color: .black.opacity(0.38), radius: 14, x: 0, y: 6)
    }

    private func insertionMarker(x: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Capsule()
                .fill(Color.white)
                .frame(width: 2.5, height: height)
                .shadow(color: Color.accentColor.opacity(0.95), radius: 6)

            Circle()
                .fill(Color.accentColor)
                .frame(width: 5, height: 5)
                .offset(y: -height / 2)
        }
        .position(x: x, y: height / 2 - 2)
        .allowsHitTesting(false)
    }

    private func dragGhost(dragState: (column: Int, insertion: Int)?) -> AnyView? {
        guard let dragState,
              let pointer = controller.dragPointer,
              controller.state.columns.indices.contains(dragState.column) else { return nil }
        let column = controller.state.columns[dragState.column]
        let x = min(Self.panelWidth - 18, max(18, pointer.x))
        let y = min(Self.panelHeight - 18, max(18, Self.panelHeight - pointer.y))

        return AnyView(
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.black.opacity(0.76))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(Color.white.opacity(0.60), lineWidth: 1.2)
                    )
                if let icon = controller.icon(for: column.bundleIdentifier) {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 16, height: 16)
                        .clipShape(RoundedRectangle(cornerRadius: 3.5))
                } else {
                    Text(String(column.appName.prefix(1)).uppercased())
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 26, height: 24)
            .shadow(color: .black.opacity(0.55), radius: 8, x: 0, y: 4)
            .scaleEffect(1.06)
            .position(x: x, y: y)
            .allowsHitTesting(false)
        )
    }
}
