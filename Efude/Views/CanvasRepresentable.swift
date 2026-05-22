import AppKit
import SwiftUI

struct CanvasRepresentable: NSViewRepresentable {
    @ObservedObject var document: CanvasDocument

    func makeNSView(context: Context) -> BitmapCanvasView {
        let view = BitmapCanvasView()
        view.document = document
        return view
    }

    func updateNSView(_ nsView: BitmapCanvasView, context: Context) {
        nsView.document = document
        nsView.needsDisplay = true
    }
}

final class BitmapCanvasView: NSView {
    weak var document: CanvasDocument?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        window?.makeFirstResponder(self)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let document else { return }
        NSGraphicsContext.current?.shouldAntialias = false
        NSColor.textBackgroundColor.setFill()
        bounds.fill()

        let rect = canvasRect(for: document)
        drawCheckerboard(in: rect, zoom: document.zoom)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.imageInterpolation = .none
        NSGraphicsContext.current?.shouldAntialias = false
        draw(document.bitmap, in: rect)
        draw(document.overlay, in: rect)
        NSGraphicsContext.restoreGraphicsState()

        drawSelection(document.normalizedSelection, canvasRect: rect, zoom: document.zoom)
        drawGridIfNeeded(in: rect, document: document)

        NSColor.separatorColor.setStroke()
        NSBezierPath(rect: rect).stroke()
    }

    override func mouseDown(with event: NSEvent) {
        guard let document, let point = imagePoint(from: event.locationInWindow, document: document) else { return }
        window?.makeFirstResponder(self)
        document.pointerDown(at: point, modifiers: event.modifierFlags)
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let document, let point = imagePoint(from: event.locationInWindow, document: document) else { return }
        document.pointerDragged(to: point, modifiers: event.modifierFlags)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let document, let point = imagePoint(from: event.locationInWindow, document: document) else { return }
        document.pointerUp(at: point, modifiers: event.modifierFlags)
        needsDisplay = true
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            document?.cancelInteraction()
            needsDisplay = true
        } else {
            super.keyDown(with: event)
        }
    }

    override func magnify(with event: NSEvent) {
        guard let document else { return }
        let scale = max(0.1, 1 + event.magnification)
        document.setZoom(document.zoom * scale)
        needsDisplay = true
    }

    private func draw(_ bitmap: NSBitmapImageRep, in rect: CGRect) {
        let image = NSImage(size: CGSize(width: bitmap.pixelsWide, height: bitmap.pixelsHigh))
        image.addRepresentation(bitmap)
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.none])
    }

    private func imagePoint(from windowPoint: CGPoint, document: CanvasDocument) -> CGPoint? {
        let viewPoint = convert(windowPoint, from: nil)
        let rect = canvasRect(for: document)
        guard rect.contains(viewPoint) else { return nil }
        let x = floor((viewPoint.x - rect.minX) / document.zoom)
        let y = floor((viewPoint.y - rect.minY) / document.zoom)
        guard x >= 0, y >= 0, x < document.size.width, y < document.size.height else { return nil }
        return CGPoint(x: x, y: y)
    }

    private func canvasRect(for document: CanvasDocument) -> CGRect {
        let width = document.size.width * document.zoom
        let height = document.size.height * document.zoom
        return CGRect(
            x: max(24, (bounds.width - width) / 2),
            y: max(24, (bounds.height - height) / 2),
            width: width,
            height: height
        )
    }

    private func drawCheckerboard(in rect: CGRect, zoom: CGFloat) {
        let tile = max(8, min(16, 8 * zoom))
        var y = rect.minY
        var row = 0
        while y < rect.maxY {
            var x = rect.minX
            var column = 0
            while x < rect.maxX {
                ((row + column).isMultiple(of: 2) ? NSColor.windowBackgroundColor : NSColor.controlBackgroundColor).setFill()
                NSRect(x: x, y: y, width: tile, height: tile).fill()
                x += tile
                column += 1
            }
            y += tile
            row += 1
        }
    }

    private func drawSelection(_ selection: CGRect?, canvasRect: CGRect, zoom: CGFloat) {
        guard let selection else { return }
        let rect = CGRect(
            x: canvasRect.minX + selection.minX * zoom,
            y: canvasRect.minY + selection.minY * zoom,
            width: selection.width * zoom,
            height: selection.height * zoom
        )
        NSColor.controlAccentColor.setStroke()
        let path = NSBezierPath(rect: rect)
        path.lineWidth = 1
        path.setLineDash([5, 3], count: 2, phase: 0)
        path.stroke()
    }

    private func drawGridIfNeeded(in rect: CGRect, document: CanvasDocument) {
        guard document.zoom >= 8 else { return }
        NSGraphicsContext.current?.shouldAntialias = false
        NSColor.separatorColor.withAlphaComponent(0.45).setStroke()
        let path = NSBezierPath()
        path.lineWidth = 1 / document.zoom

        for x in 0...Int(document.size.width) {
            let position = rect.minX + CGFloat(x) * document.zoom
            path.move(to: CGPoint(x: position, y: rect.minY))
            path.line(to: CGPoint(x: position, y: rect.maxY))
        }

        for y in 0...Int(document.size.height) {
            let position = rect.minY + CGFloat(y) * document.zoom
            path.move(to: CGPoint(x: rect.minX, y: position))
            path.line(to: CGPoint(x: rect.maxX, y: position))
        }

        path.stroke()
    }
}
