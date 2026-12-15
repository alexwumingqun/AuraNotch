import SwiftUI
@preconcurrency import AVFoundation
import AppKit

public struct CameraPreviewNSView: NSViewRepresentable {
    public let session: AVCaptureSession

    public func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        // Mirror horizontally for natural vanity mirror feel
        previewLayer.transform = CATransform3DMakeScale(-1, 1, 1)
        view.layer = previewLayer
        return view
    }

    public func updateNSView(_ nsView: NSView, context: Context) {
        if let layer = nsView.layer as? AVCaptureVideoPreviewLayer {
            layer.session = session
        }
    }
}

@MainActor
public final class CameraMirrorController: ObservableObject {
    public let session = AVCaptureSession()
    @Published public var isSessionRunning: Bool = false
    @Published public var statusMessage: String = "准备就绪"
    @Published public var ringLightIndex: Int = 0

    private let sessionQueue = DispatchQueue(label: "com.auranotch.camera.session", qos: .userInitiated)
    private var isActive = false

    public init() {}

    deinit {
        let captureSession = session
        sessionQueue.async {
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
        }
    }

    public func startMirror() {
        isActive = true
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            configureAndRunSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self, self.isActive else { return }
                    if granted {
                        self.configureAndRunSession()
                    } else {
                        self.statusMessage = "未授予摄像头权限 · 已启用虚拟柔光镜面预览"
                    }
                }
            }
        default:
            statusMessage = "可在系统设置中开启摄像头权限 · 当前为柔光镜面模拟"
        }
    }

    public func stopMirror() {
        isActive = false
        isSessionRunning = false
        let captureSession = session
        sessionQueue.async {
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
        }
    }

    private func configureAndRunSession() {
        let captureSession = session
        sessionQueue.async { [weak self] in
            if captureSession.isRunning {
                Task { @MainActor [weak self] in
                    guard let self, self.isActive else { return }
                    self.isSessionRunning = true
                }
                return
            }

            captureSession.beginConfiguration()
            captureSession.sessionPreset = .medium
            captureSession.inputs.forEach { captureSession.removeInput($0) }

            let configured: Bool
            if let device = AVCaptureDevice.default(for: .video),
               let input = try? AVCaptureDeviceInput(device: device),
               captureSession.canAddInput(input) {
                captureSession.addInput(input)
                configured = true
            } else {
                configured = false
            }
            captureSession.commitConfiguration()

            if configured {
                captureSession.startRunning()
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if !self.isActive {
                        self.stopMirror()
                        return
                    }
                    self.isSessionRunning = true
                    self.statusMessage = "FaceTime 高清镜面已开启"
                }
            } else {
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isSessionRunning = false
                    self.statusMessage = "未检测到摄像头硬件 · 已启用流光补光镜模拟"
                }
            }
        }
    }
}

public struct CameraMirrorOverlayView: View {
    @StateObject private var controller = CameraMirrorController()
    public var onClose: () -> Void

    private let ringLightColors: [(String, Color)] = [
        ("自然柔白", Color.white),
        ("落日暖金", Color(red: 1.0, green: 0.78, blue: 0.45)),
        ("清透冰蓝", Color(red: 0.45, green: 0.85, blue: 1.0)),
        ("绯樱粉雾", Color(red: 1.0, green: 0.58, blue: 0.78))
    ]

    public init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    public var body: some View {
        let activeRing = ringLightColors[controller.ringLightIndex % ringLightColors.count]

        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.14, green: 0.18, blue: 0.26),
                                Color(red: 0.07, green: 0.09, blue: 0.14)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                if controller.isSessionRunning {
                    CameraPreviewNSView(session: controller.session)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .padding(3)
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "person.crop.circle.badge.sparkles")
                            .font(.system(size: 32))
                            .foregroundStyle(activeRing.1)
                        Text(controller.statusMessage)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.75))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }
                }

                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(activeRing.1.opacity(0.85), lineWidth: 3.5)
                    .shadow(color: activeRing.1.opacity(0.55), radius: 8)
            }
            .frame(width: 210, height: 145)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("刘海随身美妆镜", systemImage: "camera.aperture")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .buttonStyle(.plain)
                }

                Text("会议前快速整理仪容，支持环形屏幕柔光补光切换。")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.65))

                HStack(spacing: 6) {
                    ForEach(Array(ringLightColors.enumerated()), id: \.offset) { idx, item in
                        Button {
                            controller.ringLightIndex = idx
                        } label: {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(item.1)
                                    .frame(width: 8, height: 8)
                                Text(item.0)
                                    .font(.system(size: 10.5, weight: .medium))
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(controller.ringLightIndex == idx ? Color.white.opacity(0.22) : Color.white.opacity(0.08))
                            )
                            .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer(minLength: 0)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
        .onAppear {
            controller.startMirror()
        }
        .onDisappear {
            controller.stopMirror()
        }
    }
}
