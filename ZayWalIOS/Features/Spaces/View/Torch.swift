import AVFoundation

/// The phone's flashlight, for scanning in the dark. System framework, no extra permission.
enum Torch {
    static var isAvailable: Bool { AVCaptureDevice.default(for: .video)?.hasTorch == true }

    static func set(_ isOn: Bool) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = isOn ? .on : .off
            device.unlockForConfiguration()
        } catch {
            // The torch is optional. Scanning works without it.
        }
    }
}
