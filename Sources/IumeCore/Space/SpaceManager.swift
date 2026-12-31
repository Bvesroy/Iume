import Foundation
import CoreGraphics
import AppKit

/// Monitors macOS Mission Control virtual spaces and multi-display desktop environments.
/// Enables independent horizontal strip layouts per physical display and virtual Space.
@MainActor
public final class SpaceManager: NSObject, ObservableObject {
    public static let shared = SpaceManager()
    
    // Callbacks
    public var onActiveSpaceChanged: ((UInt64, CGDirectDisplayID) -> Void)?
    
    // Cached space identification
    @Published public private(set) var currentSpaceId: UInt64 = 1
    
    // Lightweight cache for full-screen space lookups
    private var spaceFullScreenCache: [UInt64: Bool] = [:]
    private var lastSpaceCacheTimestamp: TimeInterval = 0
    private let spaceCacheTTL: TimeInterval = 0.25
    
    private typealias CGSConnectionID = UInt32
    private typealias CGSSpaceID = UInt64
    
    private var cgsMainConnectionIDFunc: (@convention(c) () -> CGSConnectionID)?
    private var cgsGetActiveSpaceFunc: (@convention(c) (CGSConnectionID) -> CGSSpaceID)?
    private var cgsCopyManagedDisplaySpacesFunc: (@convention(c) (CGSConnectionID) -> CFArray?)?
    
    public override init() {
        super.init()
        loadSkyLightSymbols()
        refreshCurrentSpace()
        setupSpaceObserver()
    }
    
    // MARK: - SkyLight Dynamic Symbol Resolution
    
    private func loadSkyLightSymbols() {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY) else {
            return
        }
        
        if let symConn = dlsym(handle, "CGSMainConnectionID") {
            cgsMainConnectionIDFunc = unsafeBitCast(symConn, to: (@convention(c) () -> CGSConnectionID).self)
        }
        if let symActive = dlsym(handle, "CGSGetActiveSpace") {
            cgsGetActiveSpaceFunc = unsafeBitCast(symActive, to: (@convention(c) (CGSConnectionID) -> CGSSpaceID).self)
        }
        if let symDisplaySpaces = dlsym(handle, "CGSCopyManagedDisplaySpaces") {
            cgsCopyManagedDisplaySpacesFunc = unsafeBitCast(symDisplaySpaces, to: (@convention(c) (CGSConnectionID) -> CFArray?).self)
        }
    }
    
    // MARK: - Space Querying
    
    /// Queries the currently active Space ID from the system.
    public func activeSpaceId() -> UInt64 {
        if let connFunc = cgsMainConnectionIDFunc, let activeFunc = cgsGetActiveSpaceFunc {
            let cid = connFunc()
            let spaceId = activeFunc(cid)
            if spaceId != 0 {
                return spaceId
            }
        }
        return currentSpaceId
    }
    
    /// Returns the active Space ID for a given display.
    public func activeSpaceId(for displayId: CGDirectDisplayID) -> UInt64 {
        guard let connFunc = cgsMainConnectionIDFunc,
              let displaySpacesFunc = cgsCopyManagedDisplaySpacesFunc else {
            return activeSpaceId()
        }
        
        let cid = connFunc()
        guard let displaySpaces = displaySpacesFunc(cid) as? [[String: Any]] else {
            return activeSpaceId()
        }
        
        let targetUUID: String? = {
            guard let cfUUID = CGDisplayCreateUUIDFromDisplayID(displayId)?.takeRetainedValue() else {
                return nil
            }
            return CFUUIDCreateString(nil, cfUUID) as String?
        }()
        
        func extractCurrentSpaceId(from dict: [String: Any]) -> UInt64? {
            guard let currentSpace = dict["Current Space"] as? [String: Any] else { return nil }
            return (currentSpace["ManagedSpaceID"] as? NSNumber)?.uint64Value
                ?? (currentSpace["id64"] as? NSNumber)?.uint64Value
        }
        
        // 1. Prefer exact display UUID match (or "Main" for CGMainDisplayID)
        for dict in displaySpaces {
            guard let spaceId = extractCurrentSpaceId(from: dict) else { continue }
            if let dispUUID = dict["Display Identifier"] as? String {
                if let targetUUID, dispUUID.caseInsensitiveCompare(targetUUID) == .orderedSame {
                    return spaceId
                }
                if dispUUID == "Main" && displayId == CGMainDisplayID() {
                    return spaceId
                }
            }
        }
        
        // 2. Fallback to first valid Current Space entry
        for dict in displaySpaces {
            if let spaceId = extractCurrentSpaceId(from: dict) {
                return spaceId
            }
        }
        
        return activeSpaceId()
    }
    
    /// Returns whether the currently active Space is a macOS native Full-Screen Space.
    public var isCurrentSpaceFullScreen: Bool {
        isFullScreenSpace(activeSpaceId())
    }
    
    /// Returns whether the given Space ID corresponds to a macOS native Full-Screen Space.
    public func isFullScreenSpace(_ spaceId: Int) -> Bool {
        guard spaceId > 0 else { return false }
        return isFullScreenSpace(UInt64(spaceId))
    }
    
    /// Returns whether the given Space ID corresponds to a macOS native Full-Screen Space.
    public func isFullScreenSpace(_ spaceId: UInt64) -> Bool {
        guard spaceId != 0 else { return false }
        
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastSpaceCacheTimestamp < spaceCacheTTL,
           let cached = spaceFullScreenCache[spaceId] {
            return cached
        }
        
        guard let connFunc = cgsMainConnectionIDFunc,
              let displaySpacesFunc = cgsCopyManagedDisplaySpacesFunc else {
            return false
        }
        
        let cid = connFunc()
        guard let displaySpaces = displaySpacesFunc(cid) as? [[String: Any]] else {
            return false
        }
        
        var updatedCache: [UInt64: Bool] = [:]
        for dict in displaySpaces {
            if let spaces = dict["Spaces"] as? [[String: Any]] {
                for spaceDict in spaces {
                    guard let sid = (spaceDict["ManagedSpaceID"] as? NSNumber)?.uint64Value
                            ?? (spaceDict["id64"] as? NSNumber)?.uint64Value else {
                        continue
                    }
                    let spaceType = (spaceDict["type"] as? NSNumber)?.intValue ?? 0
                    let hasTileManager = spaceDict["TileLayoutManager"] != nil
                    updatedCache[sid] = (spaceType == 4) || hasTileManager || (spaceType != 0)
                }
            }
            if let currentSpace = dict["Current Space"] as? [String: Any],
               let sid = (currentSpace["ManagedSpaceID"] as? NSNumber)?.uint64Value
                   ?? (currentSpace["id64"] as? NSNumber)?.uint64Value,
               updatedCache[sid] == nil {
                let spaceType = (currentSpace["type"] as? NSNumber)?.intValue ?? 0
                let hasTileManager = currentSpace["TileLayoutManager"] != nil
                updatedCache[sid] = (spaceType == 4) || hasTileManager || (spaceType != 0)
            }
        }
        
        spaceFullScreenCache = updatedCache
        lastSpaceCacheTimestamp = now
        return updatedCache[spaceId] ?? false
    }
    
    @discardableResult
    public func refreshCurrentSpace() -> UInt64 {
        let space = activeSpaceId()
        self.currentSpaceId = space
        return space
    }
    
    // MARK: - Observer
    
    private func setupSpaceObserver() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleSpaceChange),
            name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil
        )
    }
    
    @objc private func handleSpaceChange() {
        spaceFullScreenCache.removeAll()
        lastSpaceCacheTimestamp = 0
        let newSpaceId = refreshCurrentSpace()
        let displayId: CGDirectDisplayID = {
            if NSScreen.screens.count > 1,
               let keyWin = NSApp.keyWindow,
               let scr = keyWin.screen,
               let num = scr.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID {
                return num
            }
            return NSScreen.main?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? CGMainDisplayID()
        }()
        onActiveSpaceChanged?(newSpaceId, displayId)
    }
}
