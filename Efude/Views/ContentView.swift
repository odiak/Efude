import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var document: CanvasDocument
    let newCanvasRequest: Int

    @State private var alertMessage: String?
    @State private var isNewCanvasDialogPresented = true

    var body: some View {
        VStack(spacing: 0) {
            ScrollView([.horizontal, .vertical]) {
                CanvasRepresentable(document: document)
                    .frame(
                        minWidth: max(720, document.size.width * document.zoom + 96),
                        minHeight: max(520, document.size.height * document.zoom + 96)
                    )
            }
            .background(Color(nsColor: NSColor(calibratedWhite: 0.93, alpha: 1)))

            Divider()

            statusBar
        }
        .frame(minWidth: 720, minHeight: 560)
        .navigationTitle(document.displayTitle)
        .sheet(isPresented: $isNewCanvasDialogPresented) {
            NewCanvasDialogView(document: document, isPresented: $isNewCanvasDialogPresented)
        }
        .onAppear {
            ToolboxPanelController.shared.show(document: document)
        }
        .onChange(of: newCanvasRequest) { _, _ in
            isNewCanvasDialogPresented = true
        }
        .alert("Efude", isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage ?? "")
        }
    }

    private var statusBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                Button {
                    document.setZoom(document.zoom / 2)
                } label: {
                    Image(systemName: "minus.magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help("Zoom Out")

                Text("\(Int((document.zoom * 100).rounded()))%")
                    .monospacedDigit()
                    .frame(width: 48)

                Button {
                    document.setZoom(document.zoom * 2)
                } label: {
                    Image(systemName: "plus.magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help("Zoom In")
            }
            .frame(width: 96)

            Spacer()

            Text("\(Int(document.size.width)) x \(Int(document.size.height))")
                .foregroundStyle(.secondary)
        }
        .font(.caption)
        .controlSize(.small)
        .padding(.horizontal, 12)
        .frame(height: 28)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private enum NewCanvasPreset: String, CaseIterable, Identifiable {
    case clipboard = "From Clipboard"
    case custom = "Custom"
    case small = "640 x 480"
    case medium = "800 x 600"
    case large = "1024 x 768"
    case xlarge = "1280 x 1024"

    var id: String { rawValue }

    var size: (width: Int, height: Int)? {
        switch self {
        case .clipboard, .custom: nil
        case .small: (640, 480)
        case .medium: (800, 600)
        case .large: (1024, 768)
        case .xlarge: (1280, 1024)
        }
    }
}

private struct NewCanvasDialogView: View {
    @ObservedObject var document: CanvasDocument
    @Binding var isPresented: Bool

    @State private var preset: NewCanvasPreset = .small
    @State private var widthText = "640"
    @State private var heightText = "480"
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 22) {
            Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 16) {
                GridRow {
                    Text("Preset:")
                    Picker("Preset", selection: $preset) {
                        ForEach(NewCanvasPreset.allCases) { preset in
                            if preset == .small {
                                Divider()
                            }
                            Text(preset.rawValue).tag(preset)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 270)
                    .onChange(of: preset) { _, newValue in
                        applyPreset(newValue)
                    }
                }

                GridRow {
                    Text("Width:")
                    HStack {
                        TextField("Width", text: $widthText)
                            .frame(width: 128)
                        Text("pixels")
                    }
                }

                GridRow {
                    Text("Height:")
                    HStack {
                        TextField("Height", text: $heightText)
                            .frame(width: 128)
                        Text("pixels")
                    }
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack {
                Button("Cancel") {
                    isPresented = false
                }
                .keyboardShortcut(.cancelAction)
                .frame(width: 136)

                Spacer()

                Button("OK") {
                    createCanvas()
                }
                .keyboardShortcut(.defaultAction)
                .frame(width: 136)
            }
        }
        .font(.title3)
        .controlSize(.large)
        .padding(EdgeInsets(top: 34, leading: 42, bottom: 34, trailing: 42))
        .frame(width: 446)
    }

    private func applyPreset(_ preset: NewCanvasPreset) {
        guard let size = preset.size else { return }
        widthText = "\(size.width)"
        heightText = "\(size.height)"
    }

    private func createCanvas() {
        do {
            if preset == .clipboard {
                try document.newCanvasFromClipboard()
            } else {
                guard let width = Int(widthText), let height = Int(heightText), width > 0, height > 0 else {
                    errorMessage = "Enter a valid size."
                    return
                }
                document.newCanvas(width: width, height: height)
            }
            isPresented = false
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
