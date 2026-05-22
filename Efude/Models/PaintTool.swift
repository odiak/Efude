import SwiftUI

enum PaintTool: String, CaseIterable, Identifiable {
    case brush
    case eraser
    case line
    case rectangle
    case ellipse
    case fill
    case picker

    var id: String { rawValue }

    var title: String {
        switch self {
        case .brush: "Brush"
        case .eraser: "Eraser"
        case .line: "Line"
        case .rectangle: "Rectangle"
        case .ellipse: "Ellipse"
        case .fill: "Fill"
        case .picker: "Picker"
        }
    }

    var symbolName: String {
        switch self {
        case .brush: "paintbrush.pointed"
        case .eraser: "eraser"
        case .line: "line.diagonal"
        case .rectangle: "rectangle"
        case .ellipse: "oval"
        case .fill: "paintbucket"
        case .picker: "eyedropper"
        }
    }
}

enum ShapeStyleMode: String, CaseIterable, Identifiable {
    case stroke
    case fill
    case strokeAndFill

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stroke: "Stroke"
        case .fill: "Fill"
        case .strokeAndFill: "Both"
        }
    }
}
