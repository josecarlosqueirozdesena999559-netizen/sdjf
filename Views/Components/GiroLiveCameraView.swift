import SwiftUI
import AVFoundation
import Vision
import UIKit

private final class VisionThrottleState {
    var lastTimestamp: CFTimeInterval = 0
}

@MainActor
final class GiroCameraController: NSObject, ObservableObject {
    @Published var permissionDenied = false
    @Published var isCameraUnavailable = false
    @Published var isSessionRunning = false
    @Published var isCapturing = false
    @Published var faceDetected = false
    @Published var faceAligned = false
    @Published var guidanceText = "Posicione seu rosto dentro do oval"

    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "com.achou.giro.camera.session")
    private let videoOutputQueue = DispatchQueue(label: "com.achou.giro.camera.video")
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let visionThrottle = VisionThrottleState()

    private var position: AVCaptureDevice.Position = .back
    private var detectFaces = false
    private var isConfigured = false
    private var captureCompletion: ((UIImage?) -> Void)?

    var isCaptureBlocked: Bool {
        #if targetEnvironment(simulator)
        return permissionDenied || isCapturing
        #else
        return permissionDenied || isCameraUnavailable || isCapturing
        #endif
    }

    func start(position: AVCaptureDevice.Position, detectFaces: Bool) {
        self.position = position
        self.detectFaces = detectFaces
        self.guidanceText = detectFaces
            ? "Posicione seu rosto dentro do oval"
            : "Enquadre sua bicicleta inteira na câmera"

        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            configureAndRun()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self else { return }
                    if granted {
                        self.configureAndRun()
                    } else {
                        self.permissionDenied = true
                    }
                }
            }
        default:
            permissionDenied = true
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            Task { @MainActor in
                self.isSessionRunning = false
            }
        }
    }

    func capturePhoto(completion: @escaping (UIImage?) -> Void) {
        #if targetEnvironment(simulator)
        if isCameraUnavailable {
            completion(Self.makeSimulatorPlaceholder(isFacial: detectFaces))
            return
        }
        #endif

        guard !isCapturing else { return }
        isCapturing = true
        captureCompletion = completion

        let settings = AVCapturePhotoSettings()
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if let connection = self.photoOutput.connection(with: .video),
               connection.isVideoMirroringSupported {
                connection.isVideoMirrored = (self.position == .front)
            }
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    private func configureAndRun() {
        let desiredPosition = position
        let shouldDetectFaces = detectFaces

        sessionQueue.async { [weak self] in
            guard let self else { return }

            if !self.isConfigured {
                self.session.beginConfiguration()
                self.session.sessionPreset = .photo

                guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: desiredPosition)
                    ?? AVCaptureDevice.default(for: .video),
                      let input = try? AVCaptureDeviceInput(device: device),
                      self.session.canAddInput(input) else {
                    self.session.commitConfiguration()
                    Task { @MainActor in
                        self.isCameraUnavailable = true
                    }
                    return
                }

                self.session.addInput(input)

                if self.session.canAddOutput(self.photoOutput) {
                    self.session.addOutput(self.photoOutput)
                }

                if shouldDetectFaces && self.session.canAddOutput(self.videoOutput) {
                    self.videoOutput.alwaysDiscardsLateVideoFrames = true
                    self.videoOutput.setSampleBufferDelegate(self, queue: self.videoOutputQueue)
                    self.session.addOutput(self.videoOutput)
                }

                self.session.commitConfiguration()
                self.isConfigured = true
            }

            if !self.session.isRunning {
                self.session.startRunning()
            }

            Task { @MainActor in
                self.isCameraUnavailable = false
                self.isSessionRunning = self.session.isRunning
            }
        }
    }

    private nonisolated static func normalizedImage(from data: Data, maxDimension: CGFloat = 1080) -> UIImage? {
        guard let raw = UIImage(data: data) else { return nil }
        let size = raw.size
        guard size.width > 0, size.height > 0 else { return raw }

        let scale = min(1.0, maxDimension / max(size.width, size.height))
        let targetSize = CGSize(width: round(size.width * scale), height: round(size.height * scale))

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { _ in
            raw.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    #if targetEnvironment(simulator)
    private static func makeSimulatorPlaceholder(isFacial: Bool) -> UIImage {
        let size = CGSize(width: 720, height: 960)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            UIColor(red: 0.08, green: 0.10, blue: 0.08, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            let accent = UIColor(red: 168/255, green: 242/255, blue: 42/255, alpha: 1)
            accent.setStroke()
            let rect = CGRect(x: 160, y: 200, width: 400, height: 520)
            let path = isFacial ? UIBezierPath(ovalIn: rect) : UIBezierPath(roundedRect: rect, cornerRadius: 32)
            path.lineWidth = 6
            path.stroke()
        }
    }
    #endif
}

extension GiroCameraController: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let imageData = photo.fileDataRepresentation()
        let processed = imageData.flatMap { Self.normalizedImage(from: $0) }

        Task { @MainActor [weak self] in
            guard let self else { return }
            self.isCapturing = false
            let completion = self.captureCompletion
            self.captureCompletion = nil
            completion?(processed)
        }
    }
}

extension GiroCameraController: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let now = CACurrentMediaTime()
        // Throttle Vision face detection to ~5 checks/sec
        guard now - visionThrottle.lastTimestamp >= 0.20 else { return }
        visionThrottle.lastTimestamp = now

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let request = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .leftMirrored, options: [:])
        try? handler.perform([request])

        let faces = (request.results as? [VNFaceObservation]) ?? []
        let primary = faces.max(by: { $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height })

        let detected = primary != nil
        var aligned = false
        var message = "Posicione seu rosto dentro do oval"

        if let box = primary?.boundingBox {
            let centerX = box.midX
            let centerY = box.midY
            let area = box.width * box.height

            if area < 0.055 {
                message = "Aproxime um pouco mais o rosto"
            } else if abs(centerX - 0.5) > 0.22 || abs(centerY - 0.5) > 0.24 {
                message = "Centralize seu rosto no oval"
            } else {
                aligned = true
                message = "Rosto reconhecido · Pronto para capturar"
            }
        }

        Task { @MainActor [weak self] in
            guard let self else { return }
            self.faceDetected = detected
            self.faceAligned = aligned
            self.guidanceText = message
        }
    }
}

// MARK: - UIKit Preview Layer Wrapper
struct GiroCameraPreviewLayer: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
    }

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

// MARK: - Bank-Style Live Facial Recognition Stage
struct GiroFacialCaptureStage: View {
    @Binding var capturedImage: UIImage?
    @StateObject private var camera = GiroCameraController()

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                GiroColors.surface

                if let capturedImage {
                    Image(uiImage: capturedImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                } else if camera.permissionDenied {
                    cameraStatusPlaceholder(
                        icon: "camera.badge.ellipsis",
                        text: "Permita o acesso à câmera nos Ajustes para fazer o reconhecimento facial."
                    )
                } else if camera.isCameraUnavailable {
                    cameraStatusPlaceholder(
                        icon: "camera.fill",
                        text: "Câmera indisponível neste dispositivo."
                    )
                } else {
                    GiroCameraPreviewLayer(session: camera.session)
                }

                // Bank-style Oval Cutout Overlay when live
                if capturedImage == nil && !camera.permissionDenied && !camera.isCameraUnavailable {
                    BankOvalOverlay(isAligned: camera.faceAligned)
                }

                // Top Live Status Pill
                VStack {
                    if let _ = capturedImage {
                        statusPill(
                            text: "Foto facial capturada",
                            isPositive: true,
                            icon: "checkmark.circle.fill"
                        )
                    } else if !camera.permissionDenied && !camera.isCameraUnavailable {
                        statusPill(
                            text: camera.guidanceText,
                            isPositive: camera.faceAligned,
                            icon: camera.faceAligned ? "checkmark.circle.fill" : "faceid"
                        )
                    }
                    Spacer()
                }
                .padding(.top, 14)
                .padding(.horizontal, 12)
            }
            .frame(height: 265)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(
                        capturedImage != nil || camera.faceAligned
                            ? GiroColors.accent.opacity(0.75)
                            : GiroColors.borderStrong,
                        lineWidth: 1.5
                    )
            )

            // Capture / Retake Trigger (Camera Only)
            HStack(spacing: 12) {
                if capturedImage != nil {
                    Button {
                        capturedImage = nil
                        camera.start(position: .front, detectFaces: true)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Tirar novamente")
                                .font(.giro(15, weight: .semibold))
                        }
                        .foregroundStyle(GiroColors.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(GiroColors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(GiroColors.borderStrong, lineWidth: 1)
                        )
                    }
                    .buttonStyle(GiroScaleButtonStyle())
                } else {
                    Button {
                        camera.capturePhoto { image in
                            if let image {
                                capturedImage = image
                                camera.stop()
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if camera.isCapturing {
                                ProgressView()
                                    .tint(GiroColors.background)
                            } else {
                                Image(systemName: "camera.fill")
                                    .font(.system(size: 15, weight: .bold))
                            }
                            Text(camera.isCapturing ? "Capturando..." : "Capturar rosto")
                                .font(.giro(15, weight: .bold))
                        }
                        .foregroundStyle(GiroColors.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(GiroColors.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(camera.faceAligned ? GiroColors.accent : GiroColors.borderStrong, lineWidth: 1.2)
                        )
                    }
                    .disabled(camera.isCaptureBlocked)
                    .buttonStyle(GiroScaleButtonStyle())
                }
            }
        }
        .onAppear {
            if capturedImage == nil {
                camera.start(position: .front, detectFaces: true)
            }
        }
        .onDisappear {
            camera.stop()
        }
    }

    private func statusPill(text: String, isPositive: Bool, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(isPositive ? GiroColors.accent : GiroColors.textPrimary)
            Text(text)
                .font(.giro(12.5, weight: .semibold))
                .foregroundStyle(GiroColors.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(GiroColors.background.opacity(0.84))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(isPositive ? GiroColors.accent.opacity(0.65) : GiroColors.hairline, lineWidth: 1)
        )
    }

    private func cameraStatusPlaceholder(icon: String, text: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(GiroColors.textSecondary)
            Text(text)
                .font(.giro(13.5, weight: .medium))
                .foregroundStyle(GiroColors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
    }
}

private struct BankOvalOverlay: View {
    let isAligned: Bool

    var body: some View {
        GeometryReader { geo in
            let ovalWidth = min(geo.size.width * 0.62, 200)
            let ovalHeight = min(geo.size.height * 0.72, 245)

            ZStack {
                Color.black.opacity(0.46)
                    .mask(
                        ZStack {
                            Rectangle()
                            Ellipse()
                                .frame(width: ovalWidth, height: ovalHeight)
                                .offset(y: 10)
                                .blendMode(.destinationOut)
                        }
                        .compositingGroup()
                    )

                Ellipse()
                    .stroke(
                        isAligned ? GiroColors.accent : Color.white.opacity(0.65),
                        style: StrokeStyle(lineWidth: isAligned ? 3 : 2, dash: isAligned ? [] : [7, 5])
                    )
                    .frame(width: ovalWidth, height: ovalHeight)
                    .offset(y: 10)
                    .animation(.easeInOut(duration: 0.2), value: isAligned)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Live Rear Camera Stage for Bicycle Photo (Camera Only)
struct GiroBikeCameraStage: View {
    @Binding var capturedImage: UIImage?
    @StateObject private var camera = GiroCameraController()

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                GiroColors.surface

                if let capturedImage {
                    Image(uiImage: capturedImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                } else if camera.permissionDenied {
                    VStack(spacing: 12) {
                        Image(systemName: "camera.badge.ellipsis")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundStyle(GiroColors.textSecondary)
                        Text("Permita o acesso à câmera nos Ajustes para fotografar sua bicicleta.")
                            .font(.giro(13.5, weight: .medium))
                            .foregroundStyle(GiroColors.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                } else if camera.isCameraUnavailable {
                    VStack(spacing: 12) {
                        Image("illo_camera")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 52, height: 52)
                        Text("Câmera indisponível neste dispositivo.")
                            .font(.giro(13.5, weight: .medium))
                            .foregroundStyle(GiroColors.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                } else {
                    GiroCameraPreviewLayer(session: camera.session)
                }

                if capturedImage != nil {
                    VStack {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(GiroColors.accent)
                            Text("Foto da bicicleta capturada")
                                .font(.giro(12.5, weight: .semibold))
                                .foregroundStyle(GiroColors.textPrimary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(GiroColors.background.opacity(0.84))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(GiroColors.accent.opacity(0.65), lineWidth: 1))
                        Spacer()
                    }
                    .padding(.top, 14)
                }
            }
            .frame(height: 240)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(capturedImage != nil ? GiroColors.accent.opacity(0.75) : GiroColors.borderStrong, lineWidth: 1.5)
            )

            if capturedImage != nil {
                Button {
                    capturedImage = nil
                    camera.start(position: .back, detectFaces: false)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Tirar novamente")
                            .font(.giro(15, weight: .semibold))
                    }
                    .foregroundStyle(GiroColors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(GiroColors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(GiroColors.borderStrong, lineWidth: 1)
                    )
                }
                .buttonStyle(GiroScaleButtonStyle())
            } else {
                Button {
                    camera.capturePhoto { image in
                        if let image {
                            capturedImage = image
                            camera.stop()
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        if camera.isCapturing {
                            ProgressView()
                                .tint(GiroColors.textPrimary)
                        } else {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 15, weight: .bold))
                        }
                        Text(camera.isCapturing ? "Capturando..." : "Tirar foto da bike")
                            .font(.giro(15, weight: .bold))
                    }
                    .foregroundStyle(GiroColors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(GiroColors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(GiroColors.borderStrong, lineWidth: 1)
                    )
                }
                .disabled(camera.isCaptureBlocked)
                .buttonStyle(GiroScaleButtonStyle())
            }
        }
        .onAppear {
            if capturedImage == nil {
                camera.start(position: .back, detectFaces: false)
            }
        }
        .onDisappear {
            camera.stop()
        }
    }
}
