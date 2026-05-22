import SwiftUI

struct ToolPaletteView: View {
    @ObservedObject var document: CanvasDocument

    private let columns = [
        GridItem(.fixed(24), spacing: 5),
        GridItem(.fixed(24), spacing: 5)
    ]

    var body: some View {
        VStack(spacing: 7) {
            Text("Toolbox")
                .font(.caption2)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(PaintTool.allCases) { tool in
                    Button {
                        document.cancelInteraction()
                        document.selectedTool = tool
                    } label: {
                        Image(systemName: tool.symbolName)
                            .font(.system(size: 13))
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                    .help(tool.title)
                    .background(document.selectedTool == tool ? Color.accentColor.opacity(0.45) : Color(nsColor: .controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                }
            }

            Divider()

            if document.selectedTool == .rectangle || document.selectedTool == .ellipse {
                Picker("Shape", selection: $document.shapeMode) {
                    ForEach(ShapeStyleMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .labelsHidden()
                .frame(width: 58)
            }

            if document.selectedTool == .text {
                TextField("Text", text: $document.textValue)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 58)
                Stepper("\(Int(document.textSize))", value: $document.textSize, in: 8...96, step: 1)
                    .font(.caption)
                    .frame(width: 58)
            }

            VStack(spacing: 2) {
                Text("Stroke: \(Int(document.lineWidth))")
                    .font(.caption2)
                Slider(value: $document.lineWidth, in: 1...48, step: 1)
                    .frame(width: 54)
            }

            ZStack(alignment: .topLeading) {
                ColorPicker("Fill", selection: Binding(
                    get: { Color(nsColor: document.backgroundColor) },
                    set: { document.backgroundColor = NSColor($0) }
                ))
                .labelsHidden()
                .frame(width: 28, height: 28)
                .offset(x: 18, y: 18)

                ColorPicker("Stroke", selection: Binding(
                    get: { Color(nsColor: document.foregroundColor) },
                    set: { document.foregroundColor = NSColor($0) }
                ))
                .labelsHidden()
                .frame(width: 28, height: 28)
            }
            .frame(width: 58, height: 48)
        }
        .padding(6)
        .frame(width: 66)
    }
}
