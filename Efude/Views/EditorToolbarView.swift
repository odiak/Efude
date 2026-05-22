import SwiftUI

struct EditorToolbarView: View {
    @ObservedObject var document: CanvasDocument
    var newAction: () -> Void
    var openAction: () -> Void
    var saveAction: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: newAction) {
                Image(systemName: "doc")
            }
            .help("New")

            Button(action: openAction) {
                Image(systemName: "folder")
            }
            .help("Open")

            Button(action: saveAction) {
                Image(systemName: "square.and.arrow.down")
            }
            .help("Save")

            Divider()
                .frame(height: 22)

            Button {
                document.undo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .help("Undo")

            Picker("Shape", selection: $document.shapeMode) {
                ForEach(ShapeStyleMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 180)
            .disabled(document.selectedTool != .rectangle && document.selectedTool != .ellipse)

            HStack(spacing: 8) {
                Image(systemName: "lineweight")
                    .foregroundStyle(.secondary)
                Slider(value: $document.lineWidth, in: 1...48, step: 1)
                    .frame(width: 130)
                Text("\(Int(document.lineWidth)) px")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 42, alignment: .trailing)
            }

            Divider()
                .frame(height: 22)

            Button {
                document.setZoom(document.zoom / 2)
            } label: {
                Image(systemName: "minus.magnifyingglass")
            }
            .help("Zoom Out")

            Text("\(Int(document.zoom * 100))%")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 48)

            Button {
                document.setZoom(document.zoom * 2)
            } label: {
                Image(systemName: "plus.magnifyingglass")
            }
            .help("Zoom In")

            Spacer()

            Text(document.lastMessage)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
