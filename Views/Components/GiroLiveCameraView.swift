import SwiftUI
import AVFoundation
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

enum GiroBackgroundRemover {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// Removes background from a captured bicycle image using iOS 17 Vision instance segmentation.
    static func removeBackground(from image: UIImage) async -> UIImage {
        let downscaled = resizeIfNeeded(image, maxDimension: 1080)
        guard let cgImage = downscaled.cgImage else { return downscaled }

        return await Task.detached(priority: .userInitiated) {
            let inputCI = CIImage(cgImage: cgImage)
            let orientation = cgImagePropertyOrientation(for: downscaled.imageOrientation)
            let orientedCI = inputCI.oriented(orientation)

            let request = VNGenerateForegroundInstanceMaskRequest()
            let handler = VNImageRequestHandler(ciImage: orientedCI, options: [:])

            do {
                try handler.perform([request])
                guard let result = request.results?.first,
                      !result.allInstances.isEmpty else {
                    return downscaled
                }

                let maskBuffer = try result.generateScaledMaskForImage(
                    forInstances: result.allInstances,
                    from: handler
                )
                let maskCI = CIImage(cvPixelBuffer: maskBuffer)

                let blend = CIFilter.blendWithMask()
                blend.inputImage = orientedCI
                blend.backgroundImage = CIImage.empty()
                blend.maskImage = maskCI

                guard let outputCI = blend.outputImage else { return downscaled }
                let extent = outputCI.extent
                guard !extent.isEmpty,
                      let outCG = ciContext.createCGImage(outputCI, from: extent) else {
                    return downscaled
                }

                let transparentUI = UIImage(cgImage: outCG, scale: 1.0, orientation: .up)
                return trimTransparentEdges(transparentUI) ?? transparentUI
            } catch {
                return downscaled
            }
        }.value
    }

    private static func resizeIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return image }
        let longest = max(size.width, size.height)
        guard longest > maxDimension else { return image }

        let scale = maxDimension / longest
        let target = CGSize(width: round(size.width * scale), height: round(size.height * scale))
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    private static func trimTransparentEdges(_ image: UIImage) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let w = cg.width
        let h = cg.height
        guard w > 0, h > 0 else { return nil }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        var data = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &data,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

        var minX = w
        var minY = h
        var maxX = 0
        var maxY = 0
        for y in 0..<h {
            let row = y * w * 4
            for x in 0..<w {
                if data[row + x * 4 + 3] > 16 {
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }
        guard maxX > minX, maxY > minY else { return nil }
        let pad = 16
        let cropRect = CGRect(
            x: max(0, minX - pad),
            y: max(0, minY - pad),
            width: min(w, maxX + pad) - max(0, minX - pad),
            height: min(h, maxY + pad) - max(0, minY - pad)
        )
        guard let cropped = cg.cropping(to: cropRect) else { return nil }
        return UIImage(cgImage: cropped, scale: 1.0, orientation: .up)
    }

    private static func cgImagePropertyOrientation(for uiOrientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch uiOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}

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
        if !isFacial {
            let size = CGSize(width: 960, height: 640)
            let format = UIGraphicsImageRendererFormat()
            format.opaque = false
            return UIGraphicsImageRenderer(size: size, format: format).image { _ in
                if let bike = UIImage(named: "illo_bike") {
                    bike.draw(in: CGRect(x: 180, y: 60, width: 600, height: 520))
                }
            }
        }

        let size = CGSize(width: 720, height: 900)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            UIColor(red: 11/255, green: 14/255, blue: 12/255, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            let accent = UIColor(red: 168/255, green: 242/255, blue: 42/255, alpha: 1)
            accent.setStroke()
            let rect = CGRect(x: 140, y: 170, width: 440, height: 540)
            let path = UIBezierPath(ovalIn: rect)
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

// MARK: - Bank-Style Live Facial Recognition Stage (Admin Verification Only)
struct GiroFacialCaptureStage: View {
    @Binding var capturedImage: UIImage?
    @StateObject private var camera = GiroCameraController()

    var body: some View {
        VStack(spacing: 18) {
            // Bank-Style Guidance Brackets + Clean Pill (GIRO Palette)
            VStack(spacing: 8) {
                BankBracketsGuide(isPositive: capturedImage != nil || camera.faceAligned)
                    .frame(height: 34)

                if let _ = capturedImage {
                    statusPill(
                        text: "Foto capturada · Enviada só para o admin",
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
            }

            // Pure Bank-Style Oval Cutout on Solid GIRO Background (No Square Box)
            ZStack {
                GiroColors.background

                Group {
                    if let capturedImage {
                        Image(uiImage: capturedImage)
                            .resizable()
                            .scaledToFill()
                    } else if camera.permissionDenied {
                        cameraStatusPlaceholder(
                            icon: "camera.badge.ellipsis",
                            text: "Permita a câmera nos Ajustes para o reconhecimento facial."
                        )
                    } else if camera.isCameraUnavailable {
                        cameraStatusPlaceholder(
                            icon: "camera.fill",
                            text: "Câmera indisponível neste dispositivo."
                        )
                    } else {
                        GiroCameraPreviewLayer(session: camera.session)
                    }
                }
                .frame(width: 214, height: 252)
                .background(GiroColors.surface)
                .clipShape(Ellipse())
                .overlay(
                    Ellipse()
                        .stroke(
                            capturedImage != nil || camera.faceAligned
                                ? GiroColors.accent
                                : GiroColors.accent.opacity(0.45),
                            style: StrokeStyle(
                                lineWidth: capturedImage != nil || camera.faceAligned ? 3.5 : 2.2,
                                dash: capturedImage != nil || camera.faceAligned ? [] : [8, 6]
                            )
                        )
                        .animation(.easeInOut(duration: 0.2), value: camera.faceAligned)
                )
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)

            // Capture / Retake Trigger (User clicks to capture)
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
                    .frame(height: 52)
                    .background(GiroColors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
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
                    HStack(spacing: 9) {
                        if camera.isCapturing {
                            ProgressView()
                                .tint(GiroColors.background)
                        } else {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 16, weight: .bold))
                        }
                        Text(camera.isCapturing ? "Capturando imagem..." : "Capturar imagem")
                            .font(.giro(15.5, weight: .heavy))
                    }
                    .foregroundStyle(GiroColors.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(GiroColors.accent)
                    .clipShape(Capsule())
                }
                .disabled(camera.isCaptureBlocked)
                .buttonStyle(GiroScaleButtonStyle())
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
                .foregroundStyle(GiroColors.accent)
            Text(text)
                .font(.giro(12.5, weight: .semibold))
                .foregroundStyle(GiroColors.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(GiroColors.surface)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(isPositive ? GiroColors.accent.opacity(0.7) : GiroColors.hairline, lineWidth: 1)
        )
    }

    private func cameraStatusPlaceholder(icon: String, text: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(GiroColors.accent)
            Text(text)
                .font(.giro(13, weight: .medium))
                .foregroundStyle(GiroColors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
    }
}

private struct BankBracketsGuide: View {
    let isPositive: Bool

    var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width * 0.68, 224)
            let h = geo.size.height
            let strokeColor = isPositive ? GiroColors.accent : GiroColors.accent.opacity(0.55)

            ZStack {
                // Top-left, top-right, bottom-left, bottom-right rounded brackets (Bank Style)
                Path { p in
                    let r: CGFloat = 14
                    let arm: CGFloat = 18
                    let left = (geo.size.width - w) / 2
                    let right = left + w

                    // Top-left
                    p.move(to: CGPoint(x: left, y: arm))
                    p.addLine(to: CGPoint(x: left, y: r))
                    p.addQuadCurve(to: CGPoint(x: left + r, y: 0), control: CGPoint(x: left, y: 0))
                    p.addLine(to: CGPoint(x: left + arm + 6, y: 0))

                    // Top-right
                    p.move(to: CGPoint(x: right - arm - 6, y: 0))
                    p.addLine(to: CGPoint(x: right - r, y: 0))
                    p.addQuadCurve(to: CGPoint(x: right, y: r), control: CGPoint(x: right, y: 0))
                    p.addLine(to: CGPoint(x: right, y: arm))

                    // Bottom-left
                    p.move(to: CGPoint(x: left, y: h - arm))
                    p.addLine(to: CGPoint(x: left, y: h - r))
                    p.addQuadCurve(to: CGPoint(x: left + r, y: h), control: CGPoint(x: left, y: h))
                    p.addLine(to: CGPoint(x: left + arm + 6, y: h))

                    // Bottom-right
                    p.move(to: CGPoint(x: right - arm - 6, y: h))
                    p.addLine(to: CGPoint(x: right - r, y: h))
                    p.addQuadCurve(to: CGPoint(x: right, y: h - r), control: CGPoint(x: right, y: h))
                    p.addLine(to: CGPoint(x: right, y: h - arm))
                }
                .stroke(strokeColor, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Live Rear Camera Stage for Bicycle Photo (Auto Background Removal)
struct GiroBikeCameraStage: View {
    @Binding var capturedImage: UIImage?
    @StateObject private var camera = GiroCameraController()
    @State private var isRemovingBackground = false

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                GiroColors.surface

                if let capturedImage {
                    Image(uiImage: capturedImage)
                        .resizable()
                        .scaledToFit()
                        .padding(14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if camera.permissionDenied {
                    VStack(spacing: 12) {
                        Image(systemName: "camera.badge.ellipsis")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundStyle(GiroColors.accent)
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

                if isRemovingBackground {
                    Color.black.opacity(0.6)
                    VStack(spacing: 10) {
                        ProgressView()
                            .tint(GiroColors.accent)
                            .scaleEffect(1.1)
                        Text("Removendo fundo da bicicleta...")
                            .font(.giro(13, weight: .bold))
                            .foregroundStyle(GiroColors.textPrimary)
                    }
                } else if capturedImage != nil {
                    VStack {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(GiroColors.accent)
                            Text("Bicicleta capturada · Fundo removido")
                                .font(.giro(12.5, weight: .semibold))
                                .foregroundStyle(GiroColors.textPrimary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(GiroColors.background.opacity(0.88))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(GiroColors.accent.opacity(0.65), lineWidth: 1))
                        Spacer()
                    }
                    .padding(.top, 12)
                }
            }
            .frame(height: 228)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(capturedImage != nil ? GiroColors.accent.opacity(0.8) : GiroColors.borderStrong, lineWidth: 1.5)
            )

            if capturedImage != nil {
                Button {
                    capturedImage = nil
                    camera.start(position: .back, detectFaces: false)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Tirar nova foto da bike")
                            .font(.giro(15, weight: .semibold))
                    }
                    .foregroundStyle(GiroColors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(GiroColors.surface)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(GiroColors.borderStrong, lineWidth: 1)
                    )
                }
                .buttonStyle(GiroScaleButtonStyle())
            } else {
                Button {
                    camera.capturePhoto { image in
                        guard let image else { return }
                        camera.stop()
                        isRemovingBackground = true
                        Task {
                            let cutout = await GiroBackgroundRemover.removeBackground(from: image)
                            await MainActor.run {
                                capturedImage = cutout
                                isRemovingBackground = false
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 10) {
                        if camera.isCapturing || isRemovingBackground {
                            ProgressView()
                                .tint(GiroColors.background)
                        } else {
                            Image(systemName: "camera.shutter.button.fill")
                                .font(.system(size: 17, weight: .bold))
                        }
                        Text(camera.isCapturing ? "Capturando bike..." : "Tirar foto da bike")
                            .font(.giro(16, weight: .heavy))
                    }
                    .foregroundStyle(GiroColors.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(GiroColors.accent)
                    .clipShape(Capsule())
                    .shadow(color: GiroColors.accent.opacity(0.26), radius: 14, y: 6)
                }
                .disabled(camera.isCaptureBlocked || isRemovingBackground)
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
