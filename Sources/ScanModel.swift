import Foundation
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Taramanın bütün akışını yönetir: çekim -> model oluşturma -> STL.
@MainActor
@Observable
final class ScanModel {
    enum Phase {
        case start
        case capturing
        case reconstructing
        case done
        case failed(String)
    }

    private(set) var phase: Phase = .start
    private(set) var session: ObjectCaptureSession?
    private(set) var progress: Double = 0
    private(set) var usdzURL: URL?
    private(set) var stlURL: URL?

    private var folder: URL?
    private var task: Task<Void, Never>?

    var isSupported: Bool {
        ObjectCaptureSession.isSupported && PhotogrammetrySession.isSupported
    }

    // MARK: - Çekim

    func startScan() {
        reset()
        do {
            let folder = try makeScanFolder()
            self.folder = folder

            var configuration = ObjectCaptureSession.Configuration()
            configuration.checkpointDirectory = folder.appendingPathComponent("Checkpoints")

            let session = ObjectCaptureSession()
            session.start(
                imagesDirectory: folder.appendingPathComponent("Images"),
                configuration: configuration
            )
            self.session = session
            phase = .capturing
            UIApplication.shared.isIdleTimerDisabled = true

            task = Task { [weak self] in
                for await state in session.stateUpdates {
                    if Task.isCancelled { return }
                    switch state {
                    case .completed:
                        self?.startReconstruction()
                        return
                    case .failed(let error):
                        self?.fail(error)
                        return
                    default:
                        break
                    }
                }
            }
        } catch {
            fail(error)
        }
    }

    func cancelScan() {
        session?.cancel()
        let folder = self.folder
        reset()
        if let folder {
            try? FileManager.default.removeItem(at: folder)
        }
    }

    func reset() {
        task?.cancel()
        task = nil
        session = nil
        folder = nil
        usdzURL = nil
        stlURL = nil
        progress = 0
        phase = .start
        UIApplication.shared.isIdleTimerDisabled = false
    }

    // MARK: - Model oluşturma

    private func startReconstruction() {
        guard let folder else { return }
        // Kamera oturumu kapanmadan model oluşturma başlatılmamalı.
        session = nil
        progress = 0
        phase = .reconstructing

        task = Task { [weak self] in
            do {
                try await self?.reconstruct(in: folder)
            } catch is CancellationError {
                return
            } catch {
                self?.fail(error)
            }
        }
    }

    private func reconstruct(in folder: URL) async throws {
        var configuration = PhotogrammetrySession.Configuration()
        configuration.checkpointDirectory = folder.appendingPathComponent("Checkpoints")

        let photogrammetry = try PhotogrammetrySession(
            input: folder.appendingPathComponent("Images"),
            configuration: configuration
        )
        let output = folder.appendingPathComponent("model.usdz")
        try photogrammetry.process(requests: [.modelFile(url: output)])

        for try await event in photogrammetry.outputs {
            switch event {
            case .requestProgress(_, let fraction):
                progress = fraction
            case .requestError(_, let error):
                throw error
            case .processingCancelled:
                throw CancellationError()
            case .processingComplete:
                try Task.checkCancellation()
                usdzURL = output
                stlURL = await makeSTL(from: output, in: folder)
                phase = .done
                UIApplication.shared.isIdleTimerDisabled = false
                return
            default:
                break
            }
        }
    }

    /// STL çıkmazsa tarama yine de geçerli: USDZ elde kalır.
    private func makeSTL(from usdz: URL, in folder: URL) async -> URL? {
        let stl = folder.appendingPathComponent("model.stl")
        return await Task.detached(priority: .userInitiated) {
            do {
                try STLExporter.export(usdz: usdz, to: stl)
                return stl
            } catch {
                print("STL hatası: \(error)")
                return nil
            }
        }.value
    }

    // MARK: - Yardımcılar

    private func fail(_ error: Error) {
        session = nil
        phase = .failed(error.localizedDescription)
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func makeScanFolder() throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"

        let folder = URL.documentsDirectory
            .appendingPathComponent("Tarama_" + formatter.string(from: Date()))
        for name in ["Images", "Checkpoints"] {
            try FileManager.default.createDirectory(
                at: folder.appendingPathComponent(name),
                withIntermediateDirectories: true
            )
        }
        return folder
    }
}
