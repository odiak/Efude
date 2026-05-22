import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var document = CanvasDocument()
    @State private var alertMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            EditorToolbarView(
                document: document,
                newAction: { document.newCanvas() },
                openAction: openImage,
                saveAction: saveImage
            )

            Divider()

            HStack(spacing: 0) {
                ToolPaletteView(document: document)

                Divider()

                ScrollView([.horizontal, .vertical]) {
                    CanvasRepresentable(document: document)
                        .id(document.revision)
                        .frame(
                            minWidth: max(900, document.size.width * document.zoom + 96),
                            minHeight: max(620, document.size.height * document.zoom + 96)
                        )
                }
                .background(Color(nsColor: .textBackgroundColor))
            }
        }
        .frame(minWidth: 980, minHeight: 680)
        .navigationTitle(document.displayTitle)
        .alert("Efude", isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage ?? "")
        }
    }

    private func openImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .gif, .bmp, .tiff]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try document.openImage(from: url)
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func saveImage() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = document.fileURL?.lastPathComponent ?? "Untitled.png"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try document.saveImage(to: url)
        } catch {
            alertMessage = error.localizedDescription
        }
    }
}
