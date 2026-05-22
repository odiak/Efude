import AppKit
import Combine
import UniformTypeIdentifiers

@MainActor
final class CanvasDocument: ObservableObject {
    @Published private(set) var revision = 0
    @Published var selectedTool: PaintTool = .brush
    @Published var shapeMode: ShapeStyleMode = .stroke
    @Published var foregroundColor: NSColor = .black
    @Published var backgroundColor: NSColor = .white
    @Published var lineWidth: CGFloat = 4
    @Published var zoom: CGFloat = 1
    @Published private(set) var fileURL: URL?
    @Published private(set) var lastMessage = "Untitled 640 x 480"

    private(set) var bitmap: NSBitmapImageRep
    private(set) var overlay: NSBitmapImageRep
    private var undoStack: [NSBitmapImageRep] = []
    private var dragStart: CGPoint?
    private var lastDragPoint: CGPoint?
    private let maximumUndoCount = 24

    init(width: Int = 640, height: Int = 480) {
        bitmap = Self.makeBitmap(width: width, height: height)
        overlay = Self.makeBitmap(width: width, height: height)
        Self.fill(bitmap, color: .white)
        Self.clear(overlay)
    }

    var size: CGSize {
        CGSize(width: bitmap.pixelsWide, height: bitmap.pixelsHigh)
    }

    var displayTitle: String {
        fileURL?.lastPathComponent ?? "Untitled"
    }

    func newCanvas(width: Int = 640, height: Int = 480) {
        pushUndo()
        bitmap = Self.makeBitmap(width: width, height: height)
        overlay = Self.makeBitmap(width: width, height: height)
        Self.fill(bitmap, color: backgroundColor)
        Self.clear(overlay)
        fileURL = nil
        markChanged("New canvas \(width) x \(height)")
    }

    func openImage(from url: URL) throws {
        guard let image = NSImage(contentsOf: url),
              let source = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw EfudeError.imageLoadFailed
        }

        let nextBitmap = Self.makeBitmap(width: source.width, height: source.height)
        Self.drawImage(source, into: nextBitmap)
        bitmap = nextBitmap
        overlay = Self.makeBitmap(width: source.width, height: source.height)
        Self.clear(overlay)
        undoStack.removeAll()
        fileURL = url
        markChanged("Opened \(url.lastPathComponent)")
    }

    func saveImage(to url: URL? = nil) throws {
        let destination = url ?? fileURL
        guard let destination else {
            throw EfudeError.missingDestination
        }

        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw EfudeError.imageSaveFailed
        }

        try data.write(to: destination, options: .atomic)
        fileURL = destination
        lastMessage = "Saved \(destination.lastPathComponent)"
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        bitmap = previous
        overlay = Self.makeBitmap(width: previous.pixelsWide, height: previous.pixelsHigh)
        Self.clear(overlay)
        markChanged("Undo")
    }

    func pointerDown(at point: CGPoint, modifiers: NSEvent.ModifierFlags) {
        let color = modifiers.contains(.option) ? backgroundColor : foregroundColor
        switch selectedTool {
        case .brush, .eraser:
            dragStart = point
            lastDragPoint = point
            pushUndo()
            drawLine(on: bitmap, from: point, to: point, color: drawColor(for: selectedTool, selectedColor: color), width: lineWidth)
            markChanged(selectedTool.title)
        case .line, .rectangle, .ellipse:
            dragStart = point
            lastDragPoint = point
            Self.clear(overlay)
            drawPreview(from: point, to: point, modifiers: modifiers)
            markChanged("Preview")
        case .fill:
            pushUndo()
            floodFill(at: point, color: color)
            markChanged("Fill")
        case .picker:
            foregroundColor = colorAt(point)
            lastMessage = "Picked color"
        }
    }

    func pointerDragged(to point: CGPoint, modifiers: NSEvent.ModifierFlags) {
        guard let start = dragStart else { return }
        let color = modifiers.contains(.option) ? backgroundColor : foregroundColor

        switch selectedTool {
        case .brush, .eraser:
            let previous = lastDragPoint ?? start
            drawLine(on: bitmap, from: previous, to: point, color: drawColor(for: selectedTool, selectedColor: color), width: lineWidth)
            lastDragPoint = point
            markChanged(selectedTool.title)
        case .line, .rectangle, .ellipse:
            Self.clear(overlay)
            drawPreview(from: start, to: point, modifiers: modifiers)
            markChanged("Preview")
        case .fill, .picker:
            break
        }
    }

    func pointerUp(at point: CGPoint, modifiers: NSEvent.ModifierFlags) {
        guard let start = dragStart else { return }

        switch selectedTool {
        case .line, .rectangle, .ellipse:
            pushUndo()
            Self.clear(overlay)
            drawShape(on: bitmap, from: start, to: point, modifiers: modifiers)
            markChanged(selectedTool.title)
        case .brush, .eraser:
            markChanged(selectedTool.title)
        case .fill, .picker:
            break
        }

        dragStart = nil
        lastDragPoint = nil
    }

    func cancelInteraction() {
        dragStart = nil
        lastDragPoint = nil
        Self.clear(overlay)
        markChanged("Canceled")
    }

    func setZoom(_ nextZoom: CGFloat) {
        zoom = min(16, max(0.25, nextZoom))
    }

    private func drawPreview(from start: CGPoint, to end: CGPoint, modifiers: NSEvent.ModifierFlags) {
        drawShape(on: overlay, from: start, to: end, modifiers: modifiers)
    }

    private func drawShape(on target: NSBitmapImageRep, from start: CGPoint, to rawEnd: CGPoint, modifiers: NSEvent.ModifierFlags) {
        let end = modifiers.contains(.shift) ? constrainedEnd(from: start, to: rawEnd) : rawEnd
        switch selectedTool {
        case .line:
            drawLine(on: target, from: start, to: end, color: foregroundColor, width: lineWidth)
        case .rectangle:
            drawPath(on: target, rect: rect(from: start, to: end), oval: false)
        case .ellipse:
            drawPath(on: target, rect: rect(from: start, to: end), oval: true)
        default:
            break
        }
    }

    private func drawPath(on target: NSBitmapImageRep, rect: CGRect, oval: Bool) {
        guard let context = NSGraphicsContext(bitmapImageRep: target) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let cgContext = context.cgContext
        cgContext.translateBy(x: 0, y: CGFloat(target.pixelsHigh))
        cgContext.scaleBy(x: 1, y: -1)

        let path = oval ? NSBezierPath(ovalIn: rect) : NSBezierPath(rect: rect)
        path.lineWidth = lineWidth

        switch shapeMode {
        case .stroke:
            foregroundColor.setStroke()
            path.stroke()
        case .fill:
            foregroundColor.setFill()
            path.fill()
        case .strokeAndFill:
            backgroundColor.setFill()
            path.fill()
            foregroundColor.setStroke()
            path.stroke()
        }

        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawLine(on target: NSBitmapImageRep, from start: CGPoint, to end: CGPoint, color: NSColor, width: CGFloat) {
        guard let context = NSGraphicsContext(bitmapImageRep: target) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let cgContext = context.cgContext
        cgContext.translateBy(x: 0, y: CGFloat(target.pixelsHigh))
        cgContext.scaleBy(x: 1, y: -1)

        let path = NSBezierPath()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.move(to: CGPoint(x: start.x + 0.5, y: start.y + 0.5))
        path.line(to: CGPoint(x: end.x + 0.5, y: end.y + 0.5))
        color.setStroke()
        path.stroke()

        NSGraphicsContext.restoreGraphicsState()
    }

    private func floodFill(at point: CGPoint, color fillColor: NSColor) {
        let x = Int(point.x)
        let y = Int(point.y)
        guard contains(x: x, y: y) else { return }

        let target = colorAt(x: x, y: y)
        let replacement = fillColor.usingColorSpace(.deviceRGB) ?? fillColor
        guard !Self.colorsMatch(target, replacement) else { return }

        var queue = [(x, y)]
        var visited = Set<Int>()
        let width = bitmap.pixelsWide

        while let current = queue.popLast() {
            let key = current.1 * width + current.0
            guard !visited.contains(key), contains(x: current.0, y: current.1) else { continue }
            visited.insert(key)
            guard Self.colorsMatch(colorAt(x: current.0, y: current.1), target) else { continue }

            bitmap.setColor(replacement, atX: current.0, y: current.1)
            queue.append((current.0 + 1, current.1))
            queue.append((current.0 - 1, current.1))
            queue.append((current.0, current.1 + 1))
            queue.append((current.0, current.1 - 1))
        }
    }

    private func colorAt(_ point: CGPoint) -> NSColor {
        colorAt(x: Int(point.x), y: Int(point.y))
    }

    private func colorAt(x: Int, y: Int) -> NSColor {
        guard contains(x: x, y: y) else { return .clear }
        return bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) ?? .clear
    }

    private func contains(x: Int, y: Int) -> Bool {
        x >= 0 && y >= 0 && x < bitmap.pixelsWide && y < bitmap.pixelsHigh
    }

    private func pushUndo() {
        guard let snapshot = bitmap.copy() as? NSBitmapImageRep else { return }
        undoStack.append(snapshot)
        if undoStack.count > maximumUndoCount {
            undoStack.removeFirst()
        }
    }

    private func markChanged(_ message: String) {
        revision += 1
        lastMessage = "\(message) - \(Int(size.width)) x \(Int(size.height))"
    }

    private func drawColor(for tool: PaintTool, selectedColor: NSColor) -> NSColor {
        tool == .eraser ? backgroundColor : selectedColor
    }

    private func constrainedEnd(from start: CGPoint, to end: CGPoint) -> CGPoint {
        let dx = end.x - start.x
        let dy = end.y - start.y

        if selectedTool == .line {
            let angle = atan2(dy, dx)
            let snapped = round(angle / (.pi / 4)) * (.pi / 4)
            let length = hypot(dx, dy)
            return CGPoint(x: start.x + cos(snapped) * length, y: start.y + sin(snapped) * length)
        }

        let side = max(abs(dx), abs(dy))
        return CGPoint(x: start.x + (dx < 0 ? -side : side), y: start.y + (dy < 0 ? -side : side))
    }

    private func rect(from start: CGPoint, to end: CGPoint) -> CGRect {
        CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
    }

    static func makeBitmap(width: Int, height: Int) -> NSBitmapImageRep {
        NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
    }

    static func clear(_ target: NSBitmapImageRep) {
        guard let data = target.bitmapData else { return }
        memset(data, 0, target.bytesPerRow * target.pixelsHigh)
    }

    static func fill(_ target: NSBitmapImageRep, color: NSColor) {
        guard let context = NSGraphicsContext(bitmapImageRep: target) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        color.setFill()
        NSRect(x: 0, y: 0, width: target.pixelsWide, height: target.pixelsHigh).fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    static func drawImage(_ image: CGImage, into target: NSBitmapImageRep) {
        guard let context = NSGraphicsContext(bitmapImageRep: target) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.cgContext.interpolationQuality = .none
        context.cgContext.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        NSGraphicsContext.restoreGraphicsState()
    }

    static func colorsMatch(_ lhs: NSColor, _ rhs: NSColor) -> Bool {
        let left = lhs.usingColorSpace(.deviceRGB) ?? lhs
        let right = rhs.usingColorSpace(.deviceRGB) ?? rhs
        return abs(left.redComponent - right.redComponent) < 0.001 &&
            abs(left.greenComponent - right.greenComponent) < 0.001 &&
            abs(left.blueComponent - right.blueComponent) < 0.001 &&
            abs(left.alphaComponent - right.alphaComponent) < 0.001
    }
}

enum EfudeError: LocalizedError {
    case imageLoadFailed
    case imageSaveFailed
    case missingDestination

    var errorDescription: String? {
        switch self {
        case .imageLoadFailed: "The image could not be opened."
        case .imageSaveFailed: "The image could not be saved."
        case .missingDestination: "Choose a save location first."
        }
    }
}
