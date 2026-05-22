import SwiftUI

struct ToolPaletteView: View {
    @ObservedObject var document: CanvasDocument

    private let columns = [
        GridItem(.fixed(36), spacing: 6),
        GridItem(.fixed(36), spacing: 6)
    ]

    var body: some View {
        VStack(spacing: 10) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(PaintTool.allCases) { tool in
                    Button {
                        document.cancelInteraction()
                        document.selectedTool = tool
                    } label: {
                        Image(systemName: tool.symbolName)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(tool.title)
                    .background(document.selectedTool == tool ? Color.accentColor.opacity(0.25) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Colors")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ColorPicker("Stroke", selection: Binding(
                    get: { Color(nsColor: document.foregroundColor) },
                    set: { document.foregroundColor = NSColor($0) }
                ))
                ColorPicker("Fill", selection: Binding(
                    get: { Color(nsColor: document.backgroundColor) },
                    set: { document.backgroundColor = NSColor($0) }
                ))
            }
            .font(.caption)

            Spacer()
        }
        .padding(10)
        .frame(width: 104)
    }
}
