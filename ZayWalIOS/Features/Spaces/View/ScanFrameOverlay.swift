import SwiftUI

/// Telegram-style scan frame.
/// - Searching: a big square in the middle, corner marks breathing, a light line sweeping.
/// - Found: the frame glides and shrinks onto the QR code wherever it is on screen,
///   turns green, and follows it as it moves.
/// With Reduce Motion on, the frame still moves to the code but nothing breathes or sweeps.
struct ScanFrameOverlay: View {
    /// Where the QR code is on screen, or nil while searching.
    let target: CGRect?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBreathing = false
    @State private var isSweepingDown = false

    private let cornerRadius: CGFloat = 28

    var body: some View {
        GeometryReader { geo in
            let frame = frameRect(in: geo.size)
            let isFound = target != nil

            ZStack {
                Rectangle()
                    .fill(.black.opacity(0.55))
                    .mask {
                        Rectangle()
                            .overlay {
                                RoundedRectangle(cornerRadius: cornerRadius)
                                    .frame(width: frame.width, height: frame.height)
                                    .position(x: frame.midX, y: frame.midY)
                                    .blendMode(.destinationOut)
                            }
                            .compositingGroup()
                    }

                ZStack {
                    CornerBrackets()
                        .stroke(isFound ? Token.within : .white,
                                style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                        .scaleEffect(isFound ? 1 : (isBreathing ? 1.03 : 0.98))

                    if !isFound && !reduceMotion {
                        Capsule()
                            .fill(LinearGradient(
                                colors: [.white.opacity(0), .white.opacity(0.9), .white.opacity(0)],
                                startPoint: .leading, endPoint: .trailing))
                            .frame(width: frame.width * 0.8, height: 3)
                            .offset(y: isSweepingDown ? frame.height * 0.4 : -frame.height * 0.4)
                    }
                }
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)

                Text("Align the invite QR code inside the frame")
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Space.xl)
                    .frame(maxWidth: .infinity)
                    .position(x: geo.size.width / 2, y: searchFrame(in: geo.size).maxY + Space.xxl + Space.l)
                    .opacity(isFound ? 0 : 1)
            }
            .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.82), value: frame)
            .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: isFound)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { isBreathing = true }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { isSweepingDown = true }
        }
    }

    /// The big centered square used while searching.
    private func searchFrame(in size: CGSize) -> CGRect {
        let side = min(size.width, size.height) * 0.68
        return CGRect(x: (size.width - side) / 2, y: (size.height - side) / 2 - side * 0.12,
                      width: side, height: side)
    }

    /// The search square, or a square hugging the code with a little room around it.
    private func frameRect(in size: CGSize) -> CGRect {
        guard let target, target.width > 0, target.height > 0 else { return searchFrame(in: size) }
        let side = max(target.width, target.height) + 28
        return CGRect(x: target.midX - side / 2, y: target.midY - side / 2, width: side, height: side)
    }
}
