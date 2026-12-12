import SwiftUI
import Vision
import VisionKit

/// The one UIKit wrapper: the system QR scanner.
/// - `onTrack` reports where the first QR code is on screen (nil when it leaves view),
///   so the overlay can lock its frame onto it.
/// - `onScan` reports its text once. Whether that text is an invite is decided by
///   `InviteLink`, never here.
struct QRScannerView: UIViewControllerRepresentable {
    /// False on the simulator, when the camera is denied or restricted.
    static var isAvailable: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    let onTrack: (CGRect?) -> Void
    let onScan: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: true,
            isHighlightingEnabled: false)
        controller.delegate = context.coordinator
        try? controller.startScanning()
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onTrack: onTrack, onScan: onScan) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private let onTrack: (CGRect?) -> Void
        private let onScan: (String) -> Void
        private var trackedID: UUID?
        private var didReport = false

        init(onTrack: @escaping (CGRect?) -> Void, onScan: @escaping (String) -> Void) {
            self.onTrack = onTrack
            self.onScan = onScan
        }

        func dataScanner(_ scanner: DataScannerViewController, didAdd items: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            guard trackedID == nil else { return }
            for case .barcode(let barcode) in items {
                guard let value = barcode.payloadStringValue else { continue }
                trackedID = barcode.id
                onTrack(Self.rect(of: barcode))
                if !didReport {
                    didReport = true
                    onScan(value)
                }
                return
            }
        }

        func dataScanner(_ scanner: DataScannerViewController, didUpdate items: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            for case .barcode(let barcode) in items where barcode.id == trackedID {
                onTrack(Self.rect(of: barcode))
            }
        }

        func dataScanner(_ scanner: DataScannerViewController, didRemove items: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            if items.contains(where: { $0.id == trackedID }) {
                trackedID = nil
                onTrack(nil)
            }
        }

        /// Smallest upright rectangle around the code, in the scanner view's coordinates.
        private static func rect(of barcode: RecognizedItem.Barcode) -> CGRect {
            let b = barcode.bounds
            let xs = [b.topLeft.x, b.topRight.x, b.bottomLeft.x, b.bottomRight.x]
            let ys = [b.topLeft.y, b.topRight.y, b.bottomLeft.y, b.bottomRight.y]
            guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else { return .zero }
            return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        }
    }
}
