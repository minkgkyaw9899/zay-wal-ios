import SwiftUI

/// Full-screen camera with a Telegram-style frame. If the camera cannot be
/// used it says why and points to the typed link, which always works.
struct ScanInviteView: View {
    let onScan: (String) -> Void
    @State private var isLocked = false
    @State private var target: CGRect?
    @State private var isTorchOn = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if QRScannerView.isAvailable {
                    ZStack {
                        QRScannerView(onTrack: { target = $0 }, onScan: { found($0) })
                            .ignoresSafeArea()
                            .accessibilityLabel("Point the camera at the invite QR code. You can also type the link instead.")
                        ScanFrameOverlay(target: target)
                            .accessibilityHidden(true)
                    }
                } else {
                    ContentUnavailableView {
                        Label("Camera not available", systemImage: "camera.fill")
                    } description: {
                        Text("Allow camera access for ZayWal in Settings, or type the invite link instead.")
                    } actions: {
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .buttonStyle(.glass)
                        .controlSize(.large)
                        Button("Type the link instead") { dismiss() }
                            .frame(minHeight: 44)
                    }
                }
            }
            .navigationTitle("Scan invite")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                if QRScannerView.isAvailable && Torch.isAvailable {
                    ToolbarItem(placement: .primaryAction) {
                        Button(isTorchOn ? "Turn flashlight off" : "Turn flashlight on",
                               systemImage: isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill") {
                            isTorchOn.toggle()
                            Torch.set(isTorchOn)
                        }
                    }
                }
            }
            .onDisappear { if isTorchOn { Torch.set(false) } }
        }
    }

    /// Lets the frame glide onto the code and turn green for a moment, then hands over the text.
    private func found(_ value: String) {
        guard !isLocked else { return }
        isLocked = true
        Task {
            try? await Task.sleep(for: .milliseconds(800))
            onScan(value)
            dismiss()
        }
    }
}
