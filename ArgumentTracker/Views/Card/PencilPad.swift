// PencilPad.swift
// Technical Requirement 3: Apple Pencil handwriting with PencilKit.
// - drawingPolicy = .pencilOnly: a resting palm or a finger never draws, it scrolls instead.
// - Each pad has its own UndoManager, so Undo in "My response" never undoes "Their response".
// - Strokes save into the card on every change, keyed by the card's id, so they survive
//   switching cards and relaunching the app.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import PencilKit
import SwiftUI

final class InkCanvasView: PKCanvasView {
    private let ownUndoManager = UndoManager()
    override var undoManager: UndoManager? { ownUndoManager }
}

@MainActor
final class InkController: ObservableObject {
    weak var canvas: InkCanvasView?
    @Published var canUndo = false
    @Published var canRedo = false

    func undo() { canvas?.undoManager?.undo(); refresh() }
    func redo() { canvas?.undoManager?.redo(); refresh() }
    func clear() {
        guard let canvas, !canvas.drawing.strokes.isEmpty else { return }
        let previous = canvas.drawing
        canvas.undoManager?.registerUndo(withTarget: canvas) { target in
            target.drawing = previous
        }
        canvas.drawing = PKDrawing()
        refresh()
    }

    func refresh() {
        canUndo = canvas?.undoManager?.canUndo ?? false
        canRedo = canvas?.undoManager?.canRedo ?? false
    }
}

enum InkTool: Hashable {
    case pen(UInt32)
    case highlighter
    case eraser

    var pkTool: PKTool {
        switch self {
        case .pen(let hex):
            return PKInkingTool(.pen, color: UIColor(Color(hex: hex)), width: 2.5)
        case .highlighter:
            return PKInkingTool(.marker, color: UIColor(Brand.dropped.opacity(0.35)), width: 14)
        case .eraser:
            return PKEraserTool(.vector)
        }
    }
}

struct InkCanvas: UIViewRepresentable {
    @Binding var data: Data
    let identity: UUID
    let tool: InkTool
    let allowFinger: Bool
    let controller: InkController

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> InkCanvasView {
        let canvas = InkCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.overrideUserInterfaceStyle = .light
        canvas.isScrollEnabled = false
        canvas.drawingPolicy = allowFinger ? .anyInput : .pencilOnly
        canvas.tool = tool.pkTool
        canvas.delegate = context.coordinator
        context.coordinator.isLoading = true
        canvas.drawing = (try? PKDrawing(data: data)) ?? PKDrawing()
        context.coordinator.isLoading = false
        context.coordinator.identity = identity
        controller.canvas = canvas
        return canvas
    }

    func updateUIView(_ canvas: InkCanvasView, context: Context) {
        context.coordinator.parent = self
        canvas.tool = tool.pkTool
        canvas.drawingPolicy = allowFinger ? .anyInput : .pencilOnly
        controller.canvas = canvas
        if context.coordinator.identity != identity {
            // A different card was opened in the same view: load its strokes.
            context.coordinator.identity = identity
            context.coordinator.isLoading = true
            canvas.drawing = (try? PKDrawing(data: data)) ?? PKDrawing()
            canvas.undoManager?.removeAllActions()
            context.coordinator.isLoading = false
        }
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: InkCanvas
        var identity: UUID?
        var isLoading = false

        init(_ parent: InkCanvas) { self.parent = parent }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            guard !isLoading else { return }
            parent.data = canvasView.drawing.strokes.isEmpty ? Data() : canvasView.drawing.dataRepresentation()
            Task { @MainActor in self.parent.controller.refresh() }
        }
    }
}

/// A titled handwriting area with pen, highlighter, eraser, undo, redo, clear and "convert to text".
struct PencilPad: View {
    let title: String
    @Binding var data: Data
    let identity: UUID
    var height: CGFloat = 190
    var onConvert: ((String) -> Void)?

    @AppStorage("allowFingerDrawing") private var allowFinger = false
    @StateObject private var controller = InkController()
    @State private var tool: InkTool = .pen(0x1F2937)
    @State private var converting = false

    private let penColors: [UInt32] = [0x1F2937, 0x2563EB, 0xDC2626]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.inter(16, .semibold))
                    .foregroundStyle(Brand.ink)
                Spacer()
                if let onConvert {
                    Button {
                        let ink = data
                        converting = true
                        Task {
                            let text = await HandwritingRecognizer.recognize(ink)
                            converting = false
                            onConvert(text)
                        }
                    } label: {
                        if converting {
                            Label("Converting…", systemImage: "hourglass")
                        } else {
                            Label("Convert to text", systemImage: "character.textbox")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(data.isEmpty || converting)
                    .opacity(data.isEmpty || converting ? 0.5 : 1)
                }
            }

            HStack(spacing: 6) {
                ForEach(penColors, id: \.self) { hex in
                    Button { tool = .pen(hex) } label: {
                        Circle().fill(Color(hex: hex)).frame(width: 16, height: 16)
                            .overlay(Circle().stroke(Color.white, lineWidth: 2).padding(-1))
                            .overlay(Circle().stroke(tool == .pen(hex) ? Brand.ink : .clear, lineWidth: 2).padding(-4))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Pen")
                }
                toolButton(.highlighter, systemImage: "highlighter", label: "Highlighter")
                toolButton(.eraser, systemImage: "eraser", label: "Eraser")
                Divider().frame(height: 18)
                Button { controller.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                    .disabled(!controller.canUndo)
                    .accessibilityLabel("Undo stroke")
                Button { controller.redo() } label: { Image(systemName: "arrow.uturn.forward") }
                    .disabled(!controller.canRedo)
                    .accessibilityLabel("Redo stroke")
                Button { controller.clear() } label: { Image(systemName: "trash") }
                    .disabled(data.isEmpty)
                    .accessibilityLabel("Clear handwriting")
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Brand.ink)

            InkCanvas(data: $data, identity: identity, tool: tool, allowFinger: allowFinger, controller: controller)
                .frame(height: height)
                .background(LinedPaper())
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Brand.line))
                .overlay(alignment: .center) {
                    if data.isEmpty {
                        VStack(spacing: 4) {
                            Image(systemName: "applepencil.tip")
                            Text(allowFinger ? "Write with Apple Pencil or your finger" : "Write with Apple Pencil")
                        }
                        .font(.inter(12))
                        .foregroundStyle(Brand.faint)
                        .allowsHitTesting(false)
                    }
                }

            Toggle(isOn: $allowFinger) {
                Text("Finger drawing").font(.inter(11, .semibold)).foregroundStyle(Brand.muted)
            }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .fixedSize()
        }
        .onAppear { controller.refresh() }
    }

    private func toolButton(_ value: InkTool, systemImage: String, label: String) -> some View {
        Button { tool = value } label: {
            Image(systemName: systemImage)
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 7).fill(tool == value ? Brand.chip : .clear))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Faint ruled lines so the area reads as a notepad.
struct LinedPaper: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            var y: CGFloat = 28
            while y < size.height {
                var line = Path()
                line.move(to: CGPoint(x: 12, y: y))
                line.addLine(to: CGPoint(x: size.width - 12, y: y))
                context.stroke(line, with: .color(Brand.line.opacity(0.7)), lineWidth: 1)
                y += 28
            }
        }
    }
}
