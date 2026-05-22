//
//  EfudeApp.swift
//  Efude
//
//  Created by Kaido Iwamoto on 2026/05/22.
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

@main
struct EfudeApp: App {
    @StateObject private var document = CanvasDocument()
    @State private var newCanvasRequest = 0

    var body: some Scene {
        WindowGroup {
            ContentView(document: document, newCanvasRequest: newCanvasRequest)
        }
        .windowResizability(.contentSize)

        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New") {
                    newCanvasRequest += 1
                }
                .keyboardShortcut("n")

                Button("Open...") {
                    openImage()
                }
                .keyboardShortcut("o")

                Button("Save...") {
                    saveImage()
                }
                .keyboardShortcut("s")
            }

            CommandGroup(after: .undoRedo) {
                Button("Crop") {
                    document.cropToSelection()
                }
                .disabled(document.normalizedSelection == nil)
            }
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
            showAlert(error.localizedDescription)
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
            showAlert(error.localizedDescription)
        }
    }

    private func showAlert(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "Efude"
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
