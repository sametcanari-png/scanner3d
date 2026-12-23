import QuickLook
import SwiftUI

struct ContentView: View {
    let model: ScanModel
    @State private var previewURL: URL?

    var body: some View {
        switch model.phase {
        case .start:
            startView
        case .capturing:
            if let session = model.session {
                CaptureView(session: session, onCancel: model.cancelScan)
            }
        case .reconstructing:
            reconstructingView
        case .done:
            doneView
        case .failed(let message):
            failedView(message)
        }
    }

    private var startView: some View {
        VStack(spacing: 20) {
            Image(systemName: "cube.transparent")
                .font(.system(size: 80))
                .foregroundStyle(.tint)
            Text("3D Tarayıcı")
                .font(.largeTitle.bold())
            Text("Nesneyi iyi aydınlatılmış, düz bir yüzeye koy. Etrafında dolaşabileceğin kadar boşluk bırak.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            if model.isSupported {
                Button("Taramaya başla", action: model.startScan)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            } else {
                Text("Bu cihaz 3D nesne taramayı desteklemiyor.")
                    .foregroundStyle(.red)
            }
        }
        .padding(32)
    }

    private var reconstructingView: some View {
        VStack(spacing: 20) {
            ProgressView(value: model.progress)
            Text("Model oluşturuluyor: %\(Int(model.progress * 100))")
                .font(.headline)
                .monospacedDigit()
            Text("Birkaç dakika sürebilir. Uygulamayı kapatma.")
                .foregroundStyle(.secondary)
        }
        .padding(32)
    }

    private var doneView: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 70))
                .foregroundStyle(.green)
            Text("Model hazır")
                .font(.title.bold())

            if let usdz = model.usdzURL {
                Button("3D / AR olarak görüntüle") { previewURL = usdz }
                    .buttonStyle(.borderedProminent)
                ShareLink("USDZ paylaş (renkli)", item: usdz)
            }
            if let stl = model.stlURL {
                ShareLink("STL paylaş (3D baskı, mm)", item: stl)
            } else {
                Text("STL oluşturulamadı.")
                    .foregroundStyle(.secondary)
            }

            Button("Yeni tarama", action: model.reset)
                .padding(.top, 24)
        }
        .controlSize(.large)
        .padding(32)
        .quickLookPreview($previewURL)
    }

    private func failedView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.orange)
            Text("Tarama tamamlanamadı")
                .font(.title2.bold())
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Başa dön", action: model.reset)
                .buttonStyle(.borderedProminent)
        }
        .padding(32)
    }
}
