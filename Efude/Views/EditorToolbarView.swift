import SwiftUI

struct EditorToolbarView: View {
    @ObservedObject var document: CanvasDocument
    var newAction: () -> Void
    var openAction: () -> Void
    var saveAction: () -> Void
    @State private var widthText = "640"
    @State private var heightText = "480"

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

            if document.selectedTool == .text {
                TextField("Text", text: $document.textValue)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 150)
                Stepper("\(Int(document.textSize)) pt", value: $document.textSize, in: 8...96, step: 1)
                    .frame(width: 92)
            }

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

            Divider()
                .frame(height: 22)

            Button {
                document.cropToSelection()
                syncSizeFields()
            } label: {
                Image(systemName: "crop")
            }
            .disabled(document.normalizedSelection == nil)
            .help("Crop to Selection")

            Button {
                document.clearSelection()
            } label: {
                Image(systemName: "xmark.rectangle")
            }
            .disabled(document.normalizedSelection == nil)
            .help("Clear Selection")

            HStack(spacing: 4) {
                TextField("W", text: $widthText)
                    .frame(width: 54)
                Text("x")
                    .foregroundStyle(.secondary)
                TextField("H", text: $heightText)
                    .frame(width: 54)
                Button {
                    applyResize()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                }
                .help("Resize Canvas")
            }
            .textFieldStyle(.roundedBorder)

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
        .onAppear(perform: syncSizeFields)
        .onChange(of: document.revision) { _, _ in
            syncSizeFields()
        }
    }

    private func syncSizeFields() {
        widthText = "\(Int(document.size.width))"
        heightText = "\(Int(document.size.height))"
    }

    private func applyResize() {
        guard let width = Int(widthText), let height = Int(heightText) else { return }
        document.resizeCanvas(width: width, height: height)
        syncSizeFields()
    }
}
