//
//  OverlayVisibilityProbe.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import Cocoa
import MenuBarModel

/// Diagnostic build for #1061: logs the windows at the top of a display, front to back,
/// so a log shows what covered the tint when it went away.
enum OverlayVisibilityProbe {
    private static let diagLog = DiagLog(category: "OverlayVisibilityProbe")

    static func log(_ reason: String, screen: NSScreen, panel: NSWindow) {
        diagLog.info("[1061] \(reason): \(describe(screen: screen, panel: panel))")
    }

    static func describe(screen: NSScreen, panel: NSWindow) -> String {
        let mainHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let top = mainHeight - screen.frame.maxY
        let barHeight = screen.frame.maxY - screen.visibleFrame.maxY
        let strip = CGRect(x: screen.frame.minX, y: top, width: screen.frame.width, height: max(barHeight, 24) + 8)
        let list = (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[CFString: Any]]) ?? []
        let rows = list.compactMap { info -> String? in
            guard
                let layer = info[kCGWindowLayer] as? Int, (0 ... 30).contains(layer),
                let boundsDict = info[kCGWindowBounds] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: boundsDict),
                bounds.intersects(strip)
            else { return nil }
            let alpha = (info[kCGWindowAlpha] as? Double).map { String(format: "%.2f", $0) } ?? "?"
            let owner = info[kCGWindowOwnerName] as? String ?? "?"
            // Other apps' window titles can be private, such as tab titles; only the system's own names are kept.
            let name = owner == "Window Server" ? info[kCGWindowName] as? String ?? "" : ""
            let touches = layer == 0 && bounds.minY <= top + barHeight + 1 ? " touchesBar" : ""
            return "\(layer) a=\(alpha) \(owner) '\(name)' \(Int(bounds.minX)),\(Int(bounds.minY)) \(Int(bounds.width))x\(Int(bounds.height))\(touches)"
        }
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none"
        let panelState = "panel level=\(panel.level.rawValue) alpha=\(panel.alphaValue) visible=\(panel.isVisible) onActiveSpace=\(panel.isOnActiveSpace)"
        return "front=\(front) bar=\(Int(barHeight))pt \(panelState) | " + rows.joined(separator: " | ")
    }
}

extension MenuBarOverlayPanel {
    /// Logs the top of the display now and after macOS has had time to fade in its own bar.
    func probeAfterChange(_ reason: String) {
        OverlayVisibilityProbe.log(reason, screen: owningScreen, panel: self)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(800))
            guard let self else { return }
            OverlayVisibilityProbe.log("\(reason) +800ms", screen: owningScreen, panel: self)
        }
    }
}
