import RealityKit
import SwiftUI

/// Kamera ekranı. Apple'ın yönlendirmeli çekim arayüzünün üstüne kendi butonlarımızı koyar.
struct CaptureView: View {
    let session: ObjectCaptureSession
    let onCancel: () -> Void

    @State private var detectionFailed = false

    var body: some View {
        ZStack {
            ObjectCaptureView(session: session)
                .ignoresSafeArea()

            VStack {
                HStack {
                    Button("Vazgeç", action: onCancel)
                        .buttonStyle(.bordered)
                    Spacer()
                    Text("\(session.numberOfShotsTaken) kare")
                        .monospacedDigit()
                }

                if let hint {
                    Text(hint)
                        .padding(10)
                        .background(.black.opacity(0.6), in: Capsule())
                }

                Spacer()
                controls
            }
            .foregroundStyle(.white)
            .padding()
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch session.state {
        case .ready:
            VStack(spacing: 12) {
                if detectionFailed {
                    Text("Nesne bulunamadı. Biraz yaklaşıp tekrar dene.")
                }
                Button("Nesneyi bul") {
                    detectionFailed = !session.startDetecting()
                }
                .buttonStyle(.borderedProminent)
            }
        case .detecting:
            VStack(spacing: 12) {
                Text("Kutuyu nesneye göre ayarla")
                HStack {
                    Button("Tekrar bul") { session.resetDetection() }
                        .buttonStyle(.bordered)
                    Button("Çekime başla") { session.startCapturing() }
                        .buttonStyle(.borderedProminent)
                }
            }
        case .capturing:
            if session.userCompletedScanPass {
                VStack(spacing: 12) {
                    Text("Tur tamam. Farklı yükseklikten bir tur daha, sonucu iyileştirir.")
                        .multilineTextAlignment(.center)
                    HStack {
                        Button("Bir tur daha") { session.beginNewScanPass() }
                            .buttonStyle(.bordered)
                        finishButton
                    }
                }
            } else if session.numberOfShotsTaken >= 20 {
                finishButton
            } else {
                Text("Nesnenin etrafında yavaşça dön")
            }
        case .finishing:
            ProgressView("Kaydediliyor…")
                .tint(.white)
        default:
            EmptyView()
        }
    }

    private var finishButton: some View {
        Button("Bitir") { session.finish() }
            .buttonStyle(.borderedProminent)
    }

    private var hint: String? {
        let feedback = session.feedback
        if feedback.contains(.environmentTooDark) { return "Ortam çok karanlık" }
        if feedback.contains(.movingTooFast) { return "Daha yavaş hareket et" }
        if feedback.contains(.objectTooClose) { return "Biraz uzaklaş" }
        if feedback.contains(.objectTooFar) { return "Biraz yaklaş" }
        if feedback.contains(.outOfFieldOfView) { return "Nesneyi kadraja al" }
        if feedback.contains(.environmentLowLight) { return "Daha fazla ışık iyi olur" }
        return nil
    }
}
