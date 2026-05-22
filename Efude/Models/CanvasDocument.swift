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
    @Published var textValue = "Text"
    @Published var textSize: CGFloat = 32
    @Published private(set) var selectionRect: CGRect?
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
        selectionRect = nil
        fileURL = nil
        markChanged("New canvas \(width) x \(height)")
    }

    func newCanvasFromClipboard() throws {
        guard let image = NSImage(pasteboard: .general),
              let source = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw EfudeError.clipboardImageMissing
        }

        pushUndo()
        let nextBitmap = Self.makeBitmap(width: source.width, height: source.height)
        Self.drawImage(source, into: nextBitmap)
        bitmap = nextBitmap
        overlay = Self.makeBitmap(width: source.width, height: source.height)
        Self.clear(overlay)
        selectionRect = nil
        fileURL = nil
        markChanged("New from clipboard")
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
        selectionRect = nil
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
        selectionRect = nil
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
        case .selection:
            dragStart = point
            selectionRect = CGRect(origin: point, size: .zero)
            markChanged("Selection")
        case .text:
            pushUndo()
            drawText(at: point, value: textValue)
            markChanged("Text")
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
        case .selection:
            selectionRect = clippedRect(rect(from: start, to: point))
            markChanged("Selection")
        case .text, .fill, .picker:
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
        case .selection:
            selectionRect = clippedRect(rect(from: start, to: point))
            markChanged("Selection")
        case .text, .fill, .picker:
            break
        }

        dragStart = nil
        lastDragPoint = nil
    }

    func cancelInteraction() {
        dragStart = nil
        lastDragPoint = nil
        Self.clear(overlay)
        selectionRect = nil
        markChanged("Canceled")
    }

    func setZoom(_ nextZoom: CGFloat) {
        zoom = min(16, max(0.25, nextZoom))
    }

    func resizeCanvas(width: Int, height: Int) {
        let width = min(4096, max(1, width))
        let height = min(4096, max(1, height))
        guard width != bitmap.pixelsWide || height != bitmap.pixelsHigh else { return }

        pushUndo()
        let nextBitmap = Self.makeBitmap(width: width, height: height)
        Self.fill(nextBitmap, color: backgroundColor)
        copyPixels(from: bitmap, to: nextBitmap, rect: CGRect(x: 0, y: 0, width: min(width, bitmap.pixelsWide), height: min(height, bitmap.pixelsHigh)), destination: .zero)
        bitmap = nextBitmap
        overlay = Self.makeBitmap(width: width, height: height)
        Self.clear(overlay)
        selectionRect = nil
        markChanged("Resize canvas")
    }

    func cropToSelection() {
        guard let selection = normalizedSelection else { return }
        let width = Int(selection.width)
        let height = Int(selection.height)
        guard width > 0, height > 0 else { return }

        pushUndo()
        let nextBitmap = Self.makeBitmap(width: width, height: height)
        Self.fill(nextBitmap, color: backgroundColor)
        copyPixels(from: bitmap, to: nextBitmap, rect: selection, destination: .zero)
        bitmap = nextBitmap
        overlay = Self.makeBitmap(width: width, height: height)
        Self.clear(overlay)
        selectionRect = nil
        markChanged("Crop")
    }

    func clearSelection() {
        selectionRect = nil
        markChanged("Selection cleared")
    }

    var normalizedSelection: CGRect? {
        guard let selectionRect else { return nil }
        let clipped = clippedRect(selectionRect.integral)
        guard clipped.width > 0, clipped.height > 0 else { return nil }
        return clipped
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

    private func drawText(at point: CGPoint, value: String) {
        let value = value.isEmpty ? "Text" : value
        guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.shouldAntialias = false
        context.cgContext.setShouldAntialias(false)

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: textSize),
            .foregroundColor: foregroundColor
        ]
        let baseline = max(0, CGFloat(bitmap.pixelsHigh) - point.y - textSize)
        (value as NSString).draw(at: CGPoint(x: point.x, y: baseline), withAttributes: attributes)
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawPath(on target: NSBitmapImageRep, rect: CGRect, oval: Bool) {
        guard let context = NSGraphicsContext(bitmapImageRep: target) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let cgContext = context.cgContext
        context.shouldAntialias = false
        cgContext.setShouldAntialias(false)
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
        context.shouldAntialias = false
        cgContext.setShouldAntialias(false)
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

    private func clippedRect(_ rect: CGRect) -> CGRect {
        rect.integral.intersection(CGRect(origin: .zero, size: size))
    }

    private func copyPixels(from source: NSBitmapImageRep, to destination: NSBitmapImageRep, rect: CGRect, destination origin: CGPoint) {
        let sourceRect = rect.integral
        let width = Int(min(sourceRect.width, CGFloat(destination.pixelsWide) - origin.x))
        let height = Int(min(sourceRect.height, CGFloat(destination.pixelsHigh) - origin.y))
        guard width > 0, height > 0 else { return }

        for y in 0..<height {
            for x in 0..<width {
                let sourceX = Int(sourceRect.minX) + x
                let sourceY = Int(sourceRect.minY) + y
                let destinationX = Int(origin.x) + x
                let destinationY = Int(origin.y) + y
                if let color = source.colorAt(x: sourceX, y: sourceY) {
                    destination.setColor(color, atX: destinationX, y: destinationY)
                }
            }
        }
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
        context.shouldAntialias = false
        context.cgContext.setShouldAntialias(false)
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
    case clipboardImageMissing
    case imageLoadFailed
    case imageSaveFailed
    case missingDestination

    var errorDescription: String? {
        switch self {
        case .clipboardImageMissing: "The clipboard does not contain an image."
        case .imageLoadFailed: "The image could not be opened."
        case .imageSaveFailed: "The image could not be saved."
        case .missingDestination: "Choose a save location first."
        }
    }
}
