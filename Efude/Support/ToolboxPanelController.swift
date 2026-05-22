import AppKit
import SwiftUI

final class ToolboxPanelController {
    static let shared = ToolboxPanelController()

    private var panel: NSPanel?

    private init() {}

    func show(document: CanvasDocument) {
        if let panel {
            panel.makeKeyAndOrderFront(nil)
            return
        }

        let view = ToolPaletteView(document: document)
        let hostingView = NSHostingView(rootView: view)
        let panel = NSPanel(
            contentRect: NSRect(x: 90, y: 420, width: 74, height: 420),
            styleMask: [.titled, .utilityWindow],
            backing: .buffered,
            defer: false
        )

        panel.title = "Toolbox"
        panel.contentView = hostingView
        panel.isFloatingPanel = false
        panel.hidesOnDeactivate = false
        panel.level = .normal
        panel.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
        panel.standardWindowButton(.closeButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.setContentSize(NSSize(width: 74, height: 420))
        panel.makeKeyAndOrderFront(nil)

        self.panel = panel
    }
}
