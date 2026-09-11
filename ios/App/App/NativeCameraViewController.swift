import AVFoundation
import CoreImage
import Photos
import UIKit

enum ASCIIStyle: CaseIterable {
    case characters
    case dither
    case block
    case dots
    case mixed
    case pixelArt
    case mosaic
    case lego
    case cross
    case diamond
    case lines
    case diagonal
    case braille
    case voxel
    case disco

    var title: String {
        switch self {
        case .characters: return "Characters"
        case .dither: return "Dither"
        case .block: return "Block"
        case .dots: return "Dots"
        case .mixed: return "Mixed"
        case .pixelArt: return "Pixel Art"
        case .mosaic: return "Mosaic"
        case .lego: return "LEGO"
        case .cross: return "Cross"
        case .diamond: return "Diamond"
        case .lines: return "Lines"
        case .diagonal: return "Diagonal"
        case .braille: return "Braille"
        case .voxel: return "Voxel"
        case .disco: return "Disco"
        }
    }
}

private enum CaptureMode {
    case photo
    case video
}

private enum CameraFlashMode: CaseIterable {
    case off
    case auto
    case on

    var title: String {
        switch self {
        case .off: return "Off"
        case .auto: return "Auto"
        case .on: return "On"
        }
    }

    var symbolName: String {
        switch self {
        case .off: return "bolt.slash.fill"
        case .auto: return "bolt.badge.a.fill"
        case .on: return "bolt.fill"
        }
    }
}

enum ViewfinderFrameStyle: CaseIterable {
    case amber
    case broadcast
    case portable
    case terminal

    var title: String {
        switch self {
        case .amber: return "Tube TV"
        case .broadcast: return "Mac"
        case .portable: return "Handheld"
        case .terminal: return "Terminal"
        }
    }
}

enum AppTheme: String, CaseIterable {
    case retroOS, inkScreen, win9x, w1n

    var title: String {
        switch self {
        case .retroOS: return "Retro OS"
        case .inkScreen: return "Ink Screen"
        case .win9x: return "WIN9x"
        case .w1n: return "W1N"
        }
    }

    var colors: (desktop: UIColor, window: UIColor, panel: UIColor, title: UIColor, titleText: UIColor, accent: UIColor, ink: UIColor) {
        switch self {
        case .retroOS:
            return (.white, UIColor(white: 0.94, alpha: 1), UIColor(white: 0.84, alpha: 1), UIColor(red: 0, green: 0.47, blue: 0.84, alpha: 1), .white, UIColor(red: 0.91, green: 0.07, blue: 0.14, alpha: 1), .black)
        case .inkScreen:
            return (UIColor(white: 0.94, alpha: 1), .white, UIColor(white: 0.86, alpha: 1), .white, .black, UIColor(red: 0.56, green: 0.54, blue: 0.65, alpha: 1), UIColor(white: 0.14, alpha: 1))
        case .win9x:
            return (UIColor(red: 0.09, green: 0.31, blue: 0.29, alpha: 1), UIColor(red: 0.88, green: 0.86, blue: 0.78, alpha: 1), UIColor(red: 0.77, green: 0.75, blue: 0.67, alpha: 1), UIColor(red: 0.08, green: 0.35, blue: 0.33, alpha: 1), .white, UIColor(red: 0.12, green: 0.43, blue: 0.4, alpha: 1), .black)
        case .w1n:
            return (UIColor(red: 0, green: 0.5, blue: 0.5, alpha: 1), UIColor(white: 0.82, alpha: 1), UIColor(white: 0.72, alpha: 1), UIColor(red: 0, green: 0, blue: 0.67, alpha: 1), .white, UIColor(red: 0, green: 0, blue: 0.67, alpha: 1), .black)
        }
    }
}

private struct PixelSample {
    let col: Int
    let row: Int
    let rect: CGRect
    let luma: CGFloat
    let color: UIColor
}

final class NativeCameraViewController: UIViewController, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let captureSession = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let cameraQueue = DispatchQueue(label: "ascii.cam.camera.queue")
    private let renderQueue = DispatchQueue(
        label: "ascii.cam.render.queue",
        qos: .utility,
        autoreleaseFrequency: .workItem
    )
    private let previewUpdateGate = DispatchSemaphore(value: 1)
    private let ciContext = CIContext(options: nil)

    private let previewImageView = UIImageView()
    private let rawPreviewImageView = UIImageView()
    private let rawPreviewButton = UIButton(type: .system)
    private let themeButton = UIButton(type: .system)
    private let desktopBackground = ClassicDesktopBackgroundView()
    private let classicMenuBar = UIView()
    private let fileMenuButton = UIButton(type: .system)
    private let viewMenuButton = UIButton(type: .system)
    private let filterMenuButton = UIButton(type: .system)
    private let controlsPanel = UIView()
    private let controlsTitleBar = ClassicWindowTitleBarView(title: "CAMERA CONTROL")
    private let previewWindow = UIView()
    private let viewfinderShell = UIView()
    private let chromeView = RetroViewfinderChromeView()
    private let topMaterial = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let titleLabel = UILabel()
    private let statusLabel = UILabel()
    private let styleButton = UIButton(type: .system)
    private let lensStack = UIStackView()
    private let cameraControlsStack = UIStackView()
    private let cameraSwitchButton = UIButton(type: .system)
    private let importButton = UIButton(type: .system)
    private let modeControl = UISegmentedControl(items: ["PHOTO", "VIDEO"])
    private let shutterRingView = UIView()
    private let shutterButton = UIButton(type: .custom)
    private let libraryButton = UIButton(type: .system)
    private let flashButton = UIButton(type: .system)
    private let recordTimeLabel = UILabel()
    private let toastLabel = UILabel()
    private var previewLeadingConstraint: NSLayoutConstraint!
    private var previewTrailingConstraint: NSLayoutConstraint!
    private var previewTopConstraint: NSLayoutConstraint!
    private var previewBottomConstraint: NSLayoutConstraint!

    private var currentStyle: ASCIIStyle = .characters
    private let currentFrameStyle: ViewfinderFrameStyle = .broadcast
    private var currentTheme = AppTheme(rawValue: UserDefaults.standard.string(forKey: "asciiCamTheme") ?? "") ?? .inkScreen
    private var captureMode: CaptureMode = .photo
    private var flashMode: CameraFlashMode = .off
    private var cameraDevice: AVCaptureDevice?
    private var cameraInput: AVCaptureDeviceInput?
    private var cameraPosition: AVCaptureDevice.Position = .back
    private var selectedZoomFactor: CGFloat = 1
    private var isRawPreviewVisible = false
    private var isColorEnabled = true
    private var monochromeColor = UIColor(red: 0.95, green: 0.64, blue: 0.18, alpha: 1)
    private var cellPointSize: CGFloat = 12
    private var contrastPercent: CGFloat = 118
    private var brightnessPercent: CGFloat = 0
    private var ditherPercent: CGFloat = 64
    private var saturationPercent: CGFloat = 118
    private var lastRenderedImage: UIImage?
    private var lastOriginalImage: UIImage?
    private var lastRenderTime = CACurrentMediaTime()
    private var isSessionConfigured = false
    private var isRecording = false
    private var isSavingVideo = false
    private var recorder: FilteredVideoRecorder?
    private var originalRecorder: FilteredVideoRecorder?
    private var keepOriginalMedia = UserDefaults.standard.bool(forKey: "asciiCamKeepOriginalMedia")
    private var originalLayerEnabled = UserDefaults.standard.object(forKey: "asciiCamOriginalLayerEnabled") as? Bool ?? true
    private var originalLayerOpacity = CGFloat(UserDefaults.standard.object(forKey: "asciiCamOriginalLayerOpacity") as? Double ?? 30)
    private var recordingStartedAt = Date()
    private var recordingTimer: Timer?

    override var prefersStatusBarHidden: Bool {
        false
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        .darkContent
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white
        buildInterface()
        requestCameraAccess()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        viewfinderShell.layer.cornerRadius = 0
        previewWindow.layer.cornerRadius = 4
        previewWindow.layer.cornerCurve = .continuous
        topMaterial.layer.cornerRadius = 22
        topMaterial.layer.cornerCurve = .continuous
        toastLabel.layer.cornerRadius = 0
        toastLabel.layer.cornerCurve = .continuous
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        cameraQueue.async { [captureSession] in
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
        }
    }

    private func buildInterface() {
        buildClassicDesktop()
        buildClassicMenuBar()
        buildPreview()
        buildBottomControls()
        buildToast()
        applyTheme()
    }

    private func buildClassicDesktop() {
        desktopBackground.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(desktopBackground)
        NSLayoutConstraint.activate([
            desktopBackground.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            desktopBackground.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            desktopBackground.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            desktopBackground.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func buildClassicMenuBar() {
        classicMenuBar.translatesAutoresizingMaskIntoConstraints = false
        classicMenuBar.backgroundColor = .white
        classicMenuBar.layer.borderWidth = 2
        classicMenuBar.layer.borderColor = UIColor.black.cgColor
        view.addSubview(classicMenuBar)

        let brand = UILabel()
        brand.translatesAutoresizingMaskIntoConstraints = false
        brand.text = "▣  ASCII CAM"
        brand.textColor = .black
        brand.font = .monospacedSystemFont(ofSize: 14, weight: .black)
        classicMenuBar.addSubview(brand)

        let menus = UIStackView(arrangedSubviews: [fileMenuButton, viewMenuButton, filterMenuButton])
        menus.translatesAutoresizingMaskIntoConstraints = false
        menus.axis = .horizontal
        menus.spacing = 10
        classicMenuBar.addSubview(menus)
        [(fileMenuButton, "File"), (viewMenuButton, "View"), (filterMenuButton, "Filter")].forEach { button, title in
            button.setTitle(title, for: .normal)
            button.tintColor = .black
            button.titleLabel?.font = .monospacedSystemFont(ofSize: 13, weight: .bold)
            button.showsMenuAsPrimaryAction = true
            button.heightAnchor.constraint(equalToConstant: 40).isActive = true
        }

        NSLayoutConstraint.activate([
            classicMenuBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            classicMenuBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            classicMenuBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            classicMenuBar.heightAnchor.constraint(equalToConstant: 40),
            brand.leadingAnchor.constraint(equalTo: classicMenuBar.leadingAnchor, constant: 14),
            brand.centerYAnchor.constraint(equalTo: classicMenuBar.centerYAnchor),
            menus.leadingAnchor.constraint(equalTo: brand.trailingAnchor, constant: 10),
            menus.trailingAnchor.constraint(lessThanOrEqualTo: classicMenuBar.trailingAnchor, constant: -8),
            menus.centerYAnchor.constraint(equalTo: classicMenuBar.centerYAnchor)
        ])
        updateClassicMenus()
    }

    private func updateClassicMenus() {
        fileMenuButton.menu = UIMenu(children: [
            UIAction(title: "Photo Mode", state: captureMode == .photo ? .on : .off) { [weak self] _ in self?.setCaptureMode(.photo) },
            UIAction(title: "Video Mode", state: captureMode == .video ? .on : .off) { [weak self] _ in self?.setCaptureMode(.video) },
            UIAction(title: "Tune…", image: UIImage(systemName: "slider.horizontal.3")) { [weak self] _ in self?.showStyleSheet() },
            UIAction(title: "Settings…", image: UIImage(systemName: "gearshape")) { [weak self] _ in self?.showSettings() }
        ])
        viewMenuButton.menu = UIMenu(children: [
            UIAction(title: "Original Preview", image: UIImage(systemName: "eye"), state: isRawPreviewVisible ? .on : .off) { [weak self] _ in self?.toggleRawPreview() }
        ])
        filterMenuButton.menu = UIMenu(children: ASCIIStyle.allCases.map { style in
            UIAction(title: style.title, state: style == currentStyle ? .on : .off) { [weak self] _ in self?.selectStyle(style) }
        })
    }

    private func setCaptureMode(_ mode: CaptureMode) {
        captureMode = mode
        modeControl.selectedSegmentIndex = mode == .photo ? 0 : 1
        updateCameraDependentControls()
        updateShutterAppearance()
        updateClassicMenus()
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func buildPreview() {
        viewfinderShell.translatesAutoresizingMaskIntoConstraints = false
        viewfinderShell.backgroundColor = UIColor(red: 0.09, green: 0.055, blue: 0.028, alpha: 1)
        viewfinderShell.layer.borderWidth = 2
        viewfinderShell.layer.borderColor = UIColor.black.cgColor
        viewfinderShell.layer.shadowColor = UIColor.black.cgColor
        viewfinderShell.layer.shadowOpacity = 0.28
        viewfinderShell.layer.shadowRadius = 0
        viewfinderShell.layer.shadowOffset = CGSize(width: 5, height: 5)
        view.addSubview(viewfinderShell)

        chromeView.translatesAutoresizingMaskIntoConstraints = false
        chromeView.isUserInteractionEnabled = false
        viewfinderShell.addSubview(chromeView)

        previewWindow.translatesAutoresizingMaskIntoConstraints = false
        previewWindow.clipsToBounds = true
        previewWindow.backgroundColor = .black
        previewWindow.layer.borderWidth = 1
        previewWindow.layer.borderColor = UIColor(red: 0.95, green: 0.82, blue: 0.48, alpha: 0.32).cgColor
        viewfinderShell.addSubview(previewWindow)

        previewImageView.translatesAutoresizingMaskIntoConstraints = false
        previewImageView.contentMode = .scaleAspectFill
        previewImageView.backgroundColor = .black
        previewWindow.addSubview(previewImageView)

        rawPreviewImageView.translatesAutoresizingMaskIntoConstraints = false
        rawPreviewImageView.contentMode = .scaleAspectFill
        rawPreviewImageView.clipsToBounds = true
        rawPreviewImageView.backgroundColor = .black
        rawPreviewImageView.layer.cornerRadius = 6
        rawPreviewImageView.layer.cornerCurve = .continuous
        rawPreviewImageView.layer.borderWidth = 1
        rawPreviewImageView.layer.borderColor = UIColor(red: 1, green: 0.72, blue: 0.28, alpha: 0.72).cgColor
        rawPreviewImageView.isUserInteractionEnabled = false
        rawPreviewImageView.isHidden = true
        previewWindow.addSubview(rawPreviewImageView)

        lensStack.translatesAutoresizingMaskIntoConstraints = false
        lensStack.axis = .horizontal
        lensStack.spacing = 4
        lensStack.alignment = .center

        cameraSwitchButton.translatesAutoresizingMaskIntoConstraints = false
        cameraSwitchButton.setImage(UIImage(systemName: "camera.rotate.fill"), for: .normal)
        cameraSwitchButton.tintColor = .black
        cameraSwitchButton.backgroundColor = .white
        cameraSwitchButton.layer.borderWidth = 1.5
        cameraSwitchButton.layer.borderColor = UIColor.black.cgColor
        cameraSwitchButton.accessibilityLabel = "Switch camera"
        cameraSwitchButton.addTarget(self, action: #selector(switchCamera), for: .touchUpInside)

        rawPreviewButton.translatesAutoresizingMaskIntoConstraints = false
        rawPreviewButton.setImage(UIImage(systemName: "eye"), for: .normal)
        rawPreviewButton.tintColor = .black
        rawPreviewButton.backgroundColor = .white
        rawPreviewButton.layer.borderWidth = 1.5
        rawPreviewButton.layer.borderColor = UIColor.black.cgColor
        rawPreviewButton.accessibilityLabel = "Original preview"
        rawPreviewButton.accessibilityValue = "Off"
        rawPreviewButton.addTarget(self, action: #selector(toggleRawPreview), for: .touchUpInside)

        styleButton.translatesAutoresizingMaskIntoConstraints = false
        styleButton.backgroundColor = .clear
        styleButton.showsMenuAsPrimaryAction = true
        viewfinderShell.addSubview(styleButton)
        updateStyleMenu()

        themeButton.translatesAutoresizingMaskIntoConstraints = false
        themeButton.setTitle("Macintosh", for: .normal)
        themeButton.titleLabel?.font = .monospacedSystemFont(ofSize: 9, weight: .bold)
        themeButton.accessibilityHint = "Select app theme"
        themeButton.addTarget(self, action: #selector(showThemePicker), for: .touchUpInside)
        viewfinderShell.addSubview(themeButton)
        updateThemeMenu()

        let previousStyleGesture = UISwipeGestureRecognizer(target: self, action: #selector(handleStyleSwipe(_:)))
        previousStyleGesture.direction = .right
        previewWindow.addGestureRecognizer(previousStyleGesture)

        let nextStyleGesture = UISwipeGestureRecognizer(target: self, action: #selector(handleStyleSwipe(_:)))
        nextStyleGesture.direction = .left
        previewWindow.addGestureRecognizer(nextStyleGesture)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "ASCII CAMERA"
        titleLabel.textColor = UIColor(red: 1, green: 0.84, blue: 0.52, alpha: 1)
        titleLabel.font = .monospacedSystemFont(ofSize: 15, weight: .bold)
        viewfinderShell.addSubview(titleLabel)

        previewLeadingConstraint = previewWindow.leadingAnchor.constraint(equalTo: viewfinderShell.leadingAnchor, constant: 32)
        previewTrailingConstraint = previewWindow.trailingAnchor.constraint(equalTo: viewfinderShell.trailingAnchor, constant: -32)
        previewTopConstraint = previewWindow.topAnchor.constraint(equalTo: viewfinderShell.topAnchor, constant: 48)
        previewBottomConstraint = previewWindow.bottomAnchor.constraint(equalTo: viewfinderShell.bottomAnchor, constant: -42)

        NSLayoutConstraint.activate([
            viewfinderShell.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            viewfinderShell.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            viewfinderShell.topAnchor.constraint(equalTo: classicMenuBar.bottomAnchor, constant: 12),
            viewfinderShell.heightAnchor.constraint(equalTo: viewfinderShell.widthAnchor, multiplier: 1.32),

            chromeView.leadingAnchor.constraint(equalTo: viewfinderShell.leadingAnchor),
            chromeView.trailingAnchor.constraint(equalTo: viewfinderShell.trailingAnchor),
            chromeView.topAnchor.constraint(equalTo: viewfinderShell.topAnchor),
            chromeView.bottomAnchor.constraint(equalTo: viewfinderShell.bottomAnchor),

            previewLeadingConstraint,
            previewTrailingConstraint,
            previewTopConstraint,
            previewBottomConstraint,

            previewImageView.leadingAnchor.constraint(equalTo: previewWindow.leadingAnchor),
            previewImageView.trailingAnchor.constraint(equalTo: previewWindow.trailingAnchor),
            previewImageView.topAnchor.constraint(equalTo: previewWindow.topAnchor),
            previewImageView.bottomAnchor.constraint(equalTo: previewWindow.bottomAnchor),

            rawPreviewImageView.trailingAnchor.constraint(equalTo: previewWindow.trailingAnchor, constant: -8),
            rawPreviewImageView.topAnchor.constraint(equalTo: previewWindow.topAnchor, constant: 52),
            rawPreviewImageView.widthAnchor.constraint(equalToConstant: 76),
            rawPreviewImageView.heightAnchor.constraint(equalToConstant: 104),

            styleButton.leadingAnchor.constraint(equalTo: previewWindow.leadingAnchor, constant: 8),
            styleButton.bottomAnchor.constraint(equalTo: previewWindow.bottomAnchor, constant: -4),
            styleButton.heightAnchor.constraint(equalToConstant: 44),

            themeButton.centerXAnchor.constraint(equalTo: viewfinderShell.centerXAnchor),
            themeButton.bottomAnchor.constraint(equalTo: viewfinderShell.bottomAnchor, constant: -25),
            themeButton.widthAnchor.constraint(equalToConstant: 110),
            themeButton.heightAnchor.constraint(equalToConstant: 24),

            titleLabel.centerXAnchor.constraint(equalTo: viewfinderShell.centerXAnchor),
            titleLabel.topAnchor.constraint(equalTo: viewfinderShell.topAnchor, constant: 8),
            titleLabel.heightAnchor.constraint(equalToConstant: 22)
        ])
        applyFrameStyle()
    }

    private func applyFrameStyle() {
        chromeView.frameStyle = currentFrameStyle
        let palette = RetroViewfinderChromeView.palette(for: currentFrameStyle)
        previewLeadingConstraint.constant = palette.screenInsets.left
        previewTrailingConstraint.constant = -palette.screenInsets.right
        previewTopConstraint.constant = palette.screenInsets.top
        previewBottomConstraint.constant = -palette.screenInsets.bottom
        viewfinderShell.backgroundColor = palette.shell
        viewfinderShell.layer.borderColor = UIColor.black.cgColor
        titleLabel.textColor = .black
        rawPreviewImageView.layer.borderColor = palette.accent.withAlphaComponent(0.72).cgColor
        if isRawPreviewVisible { rawPreviewButton.tintColor = palette.accent }
        updateClassicMenus()
    }

    private func updateThemeMenu() {
        themeButton.accessibilityLabel = "Theme, \(currentTheme.title)"
    }

    @objc private func showThemePicker() {
        let picker = RetroThemePickerViewController(selectedTheme: currentTheme)
        picker.onSelect = { [weak self, weak picker] theme in
            guard let self else { return }
            self.currentTheme = theme
            UserDefaults.standard.set(theme.rawValue, forKey: "asciiCamTheme")
            self.applyTheme()
            picker?.dismiss(animated: false)
            UISelectionFeedbackGenerator().selectionChanged()
        }
        picker.modalPresentationStyle = .overFullScreen
        picker.modalTransitionStyle = .crossDissolve
        present(picker, animated: true)
    }

    private func applyTheme() {
        let colors = currentTheme.colors
        view.backgroundColor = colors.desktop
        desktopBackground.theme = currentTheme
        classicMenuBar.backgroundColor = colors.window
        chromeView.appTheme = currentTheme
        controlsPanel.backgroundColor = colors.window
        controlsTitleBar.theme = currentTheme
        titleLabel.textColor = colors.titleText
        themeButton.tintColor = colors.ink
        themeButton.backgroundColor = colors.panel
        themeButton.layer.borderWidth = 1
        themeButton.layer.borderColor = colors.ink.cgColor
        modeControl.backgroundColor = colors.panel
        modeControl.selectedSegmentTintColor = colors.title
        modeControl.setTitleTextAttributes([.foregroundColor: colors.ink], for: .normal)
        modeControl.setTitleTextAttributes([.foregroundColor: colors.titleText], for: .selected)
        [cameraSwitchButton, rawPreviewButton, libraryButton, flashButton].forEach {
            $0.backgroundColor = colors.window
            $0.tintColor = colors.ink
            $0.layer.borderColor = colors.ink.cgColor
        }
        shutterRingView.backgroundColor = colors.window
        shutterRingView.layer.borderColor = colors.ink.cgColor
        shutterButton.backgroundColor = colors.window
        shutterButton.layer.borderColor = colors.ink.cgColor
        [fileMenuButton, viewMenuButton, filterMenuButton].forEach { $0.tintColor = colors.ink }
        updateThemeMenu()
        updateStyleMenu()
    }

    @objc private func toggleRawPreview() {
        isRawPreviewVisible.toggle()
        rawPreviewImageView.isHidden = !isRawPreviewVisible
        rawPreviewButton.setImage(UIImage(systemName: isRawPreviewVisible ? "eye.fill" : "eye"), for: .normal)
        rawPreviewButton.tintColor = isRawPreviewVisible
            ? currentTheme.colors.accent
            : currentTheme.colors.ink
        rawPreviewButton.accessibilityValue = isRawPreviewVisible ? "On" : "Off"
        if !isRawPreviewVisible {
            rawPreviewImageView.image = nil
        }
        UISelectionFeedbackGenerator().selectionChanged()
        updateClassicMenus()
    }

    private func buildTopBar() {
        topMaterial.translatesAutoresizingMaskIntoConstraints = false
        topMaterial.clipsToBounds = true
        view.addSubview(topMaterial)

        let titleStack = UIStackView()
        titleStack.axis = .vertical
        titleStack.spacing = 2
        titleStack.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.text = "ASCII CAM"
        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 18, weight: .semibold)

        statusLabel.text = "NATIVE CAMERA"
        statusLabel.textColor = UIColor(white: 1, alpha: 0.62)
        statusLabel.font = .monospacedSystemFont(ofSize: 10, weight: .semibold)

        titleStack.addArrangedSubview(titleLabel)
        titleStack.addArrangedSubview(statusLabel)

        importButton.setImage(UIImage(systemName: "photo.on.rectangle"), for: .normal)
        importButton.tintColor = .white
        importButton.addTarget(self, action: #selector(showImportComingSoon), for: .touchUpInside)

        let content = topMaterial.contentView
        content.addSubview(importButton)
        content.addSubview(titleStack)

        [importButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            $0.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
            $0.heightAnchor.constraint(equalToConstant: 44).isActive = true
        }

        NSLayoutConstraint.activate([
            topMaterial.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            topMaterial.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            topMaterial.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            topMaterial.heightAnchor.constraint(equalToConstant: 58),

            importButton.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 8),
            importButton.centerYAnchor.constraint(equalTo: content.centerYAnchor),

            titleStack.leadingAnchor.constraint(equalTo: importButton.trailingAnchor, constant: 8),
            titleStack.centerYAnchor.constraint(equalTo: content.centerYAnchor)
        ])
    }

    private func updateStyleMenu() {
        var configuration = UIButton.Configuration.plain()
        configuration.title = currentStyle.title
        configuration.baseForegroundColor = currentTheme.colors.accent
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 4, bottom: 8, trailing: 8)
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var updated = attributes
            updated.font = .monospacedSystemFont(ofSize: 13, weight: .semibold)
            return updated
        }
        styleButton.configuration = configuration
        styleButton.accessibilityLabel = "Filter, \(currentStyle.title)"
        styleButton.accessibilityHint = "Opens the filter list"
        styleButton.menu = UIMenu(
            title: "Filter",
            options: .displayInline,
            children: ASCIIStyle.allCases.map { style in
                UIAction(
                    title: style.title,
                    state: style == currentStyle ? .on : .off
                ) { [weak self] _ in
                    self?.selectStyle(style)
                }
            }
        )
    }

    private func selectStyle(_ style: ASCIIStyle) {
        currentStyle = style
        updateStyleMenu()
        updateClassicMenus()
        UISelectionFeedbackGenerator().selectionChanged()
    }

    @objc private func handleStyleSwipe(_ gesture: UISwipeGestureRecognizer) {
        let styles = ASCIIStyle.allCases
        guard let currentIndex = styles.firstIndex(of: currentStyle) else { return }

        let offset = gesture.direction == .left ? 1 : -1
        let nextIndex = (currentIndex + offset + styles.count) % styles.count
        selectStyle(styles[nextIndex])
    }

    private func buildBottomControls() {
        controlsPanel.translatesAutoresizingMaskIntoConstraints = false
        controlsPanel.backgroundColor = .white
        controlsPanel.layer.borderWidth = 2
        controlsPanel.layer.borderColor = UIColor.black.cgColor
        controlsPanel.layer.shadowColor = UIColor.black.cgColor
        controlsPanel.layer.shadowOpacity = 0.25
        controlsPanel.layer.shadowRadius = 0
        controlsPanel.layer.shadowOffset = CGSize(width: 4, height: 4)
        view.addSubview(controlsPanel)

        controlsTitleBar.translatesAutoresizingMaskIntoConstraints = false
        controlsPanel.addSubview(controlsTitleBar)

        modeControl.selectedSegmentIndex = 0
        modeControl.selectedSegmentTintColor = .black
        modeControl.backgroundColor = .white
        modeControl.setTitleTextAttributes([.foregroundColor: UIColor.black, .font: UIFont.monospacedSystemFont(ofSize: 12, weight: .bold)], for: .normal)
        modeControl.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.monospacedSystemFont(ofSize: 12, weight: .bold)], for: .selected)
        modeControl.addTarget(self, action: #selector(modeChanged), for: .valueChanged)
        modeControl.translatesAutoresizingMaskIntoConstraints = false
        modeControl.layer.cornerRadius = 0
        modeControl.clipsToBounds = true

        shutterRingView.translatesAutoresizingMaskIntoConstraints = false
        shutterRingView.backgroundColor = .white
        shutterRingView.isUserInteractionEnabled = false
        shutterRingView.layer.cornerRadius = 45
        shutterRingView.layer.borderWidth = 2
        shutterRingView.layer.borderColor = UIColor.black.cgColor

        shutterButton.translatesAutoresizingMaskIntoConstraints = false
        shutterButton.backgroundColor = .white
        shutterButton.layer.cornerRadius = 39
        shutterButton.layer.cornerCurve = .continuous
        shutterButton.layer.borderWidth = 4
        shutterButton.layer.borderColor = UIColor.black.cgColor
        shutterButton.addTarget(self, action: #selector(shutterPressed), for: .touchUpInside)

        libraryButton.translatesAutoresizingMaskIntoConstraints = false
        libraryButton.setImage(UIImage(systemName: "wand.and.stars"), for: .normal)
        libraryButton.tintColor = .black
        libraryButton.backgroundColor = .white
        libraryButton.layer.borderWidth = 2
        libraryButton.layer.borderColor = UIColor.black.cgColor
        libraryButton.addTarget(self, action: #selector(showStyleSheet), for: .touchUpInside)

        recordTimeLabel.translatesAutoresizingMaskIntoConstraints = false
        recordTimeLabel.text = "00:00"
        recordTimeLabel.textColor = .black
        recordTimeLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        recordTimeLabel.textAlignment = .center
        recordTimeLabel.isHidden = true

        flashButton.translatesAutoresizingMaskIntoConstraints = false
        flashButton.tintColor = .black
        flashButton.backgroundColor = .white
        flashButton.layer.borderWidth = 2
        flashButton.layer.borderColor = UIColor.black.cgColor
        flashButton.showsMenuAsPrimaryAction = true
        flashButton.accessibilityHint = "Select photo flash mode"
        updateFlashMenu()

        cameraControlsStack.translatesAutoresizingMaskIntoConstraints = false
        cameraControlsStack.axis = .horizontal
        cameraControlsStack.spacing = 8
        cameraControlsStack.alignment = .center
        cameraControlsStack.addArrangedSubview(lensStack)
        cameraControlsStack.addArrangedSubview(cameraSwitchButton)
        cameraControlsStack.addArrangedSubview(rawPreviewButton)

        let content = controlsPanel
        content.addSubview(modeControl)
        content.addSubview(cameraControlsStack)
        content.addSubview(libraryButton)
        content.addSubview(shutterRingView)
        content.addSubview(shutterButton)
        content.addSubview(flashButton)
        content.addSubview(recordTimeLabel)

        NSLayoutConstraint.activate([
            controlsPanel.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            controlsPanel.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            controlsPanel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            controlsPanel.heightAnchor.constraint(equalToConstant: 218),

            controlsTitleBar.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            controlsTitleBar.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            controlsTitleBar.topAnchor.constraint(equalTo: content.topAnchor),
            controlsTitleBar.heightAnchor.constraint(equalToConstant: 28),

            modeControl.topAnchor.constraint(equalTo: controlsTitleBar.bottomAnchor, constant: 10),
            modeControl.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            modeControl.widthAnchor.constraint(equalToConstant: 196),
            modeControl.heightAnchor.constraint(equalToConstant: 34),

            cameraControlsStack.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            cameraControlsStack.topAnchor.constraint(equalTo: modeControl.bottomAnchor, constant: 4),
            cameraControlsStack.heightAnchor.constraint(equalToConstant: 36),
            cameraSwitchButton.widthAnchor.constraint(equalToConstant: 36),
            cameraSwitchButton.heightAnchor.constraint(equalToConstant: 36),
            rawPreviewButton.widthAnchor.constraint(equalToConstant: 36),
            rawPreviewButton.heightAnchor.constraint(equalToConstant: 36),

            shutterRingView.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            shutterRingView.topAnchor.constraint(equalTo: cameraControlsStack.bottomAnchor, constant: 8),
            shutterRingView.widthAnchor.constraint(equalToConstant: 90),
            shutterRingView.heightAnchor.constraint(equalToConstant: 90),
            shutterButton.centerXAnchor.constraint(equalTo: shutterRingView.centerXAnchor),
            shutterButton.centerYAnchor.constraint(equalTo: shutterRingView.centerYAnchor),
            shutterButton.widthAnchor.constraint(equalToConstant: 72),
            shutterButton.heightAnchor.constraint(equalToConstant: 72),

            libraryButton.centerYAnchor.constraint(equalTo: shutterButton.centerYAnchor),
            libraryButton.trailingAnchor.constraint(equalTo: shutterButton.leadingAnchor, constant: -58),
            libraryButton.widthAnchor.constraint(equalToConstant: 48),
            libraryButton.heightAnchor.constraint(equalToConstant: 48),

            flashButton.centerYAnchor.constraint(equalTo: shutterButton.centerYAnchor),
            flashButton.leadingAnchor.constraint(equalTo: shutterButton.trailingAnchor, constant: 58),
            flashButton.widthAnchor.constraint(equalToConstant: 48),
            flashButton.heightAnchor.constraint(equalToConstant: 48),

            recordTimeLabel.centerYAnchor.constraint(equalTo: shutterButton.centerYAnchor),
            recordTimeLabel.leadingAnchor.constraint(equalTo: shutterButton.trailingAnchor, constant: 48),
            recordTimeLabel.widthAnchor.constraint(equalToConstant: 72)
        ])
    }

    private func buildToast() {
        toastLabel.translatesAutoresizingMaskIntoConstraints = false
        toastLabel.textColor = .white
        toastLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        toastLabel.textAlignment = .center
        toastLabel.backgroundColor = UIColor(white: 0, alpha: 0.72)
        toastLabel.clipsToBounds = true
        toastLabel.alpha = 0
        view.addSubview(toastLabel)

        NSLayoutConstraint.activate([
            toastLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toastLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -224),
            toastLabel.heightAnchor.constraint(equalToConstant: 36),
            toastLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 180)
        ])
    }

    private func requestCameraAccess() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureSessionIfNeeded()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    granted ? self?.configureSessionIfNeeded() : self?.showPermissionState()
                }
            }
        default:
            showPermissionState()
        }
    }

    private func configureSessionIfNeeded() {
        guard !isSessionConfigured else { return }
        isSessionConfigured = true
        statusLabel.text = "STARTING CAMERA"

        cameraQueue.async { [weak self] in
            guard let self else { return }
            self.captureSession.beginConfiguration()
            self.captureSession.sessionPreset = .medium

            guard
                let device = self.preferredCamera(position: .back),
                let input = try? AVCaptureDeviceInput(device: device),
                self.captureSession.canAddInput(input)
            else {
                DispatchQueue.main.async { self.showToast("Camera unavailable") }
                self.captureSession.commitConfiguration()
                return
            }

            self.captureSession.addInput(input)
            self.cameraDevice = device
            self.cameraInput = input
            self.videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ]
            self.videoOutput.alwaysDiscardsLateVideoFrames = true
            self.videoOutput.setSampleBufferDelegate(self, queue: self.renderQueue)

            if self.captureSession.canAddOutput(self.videoOutput) {
                self.captureSession.addOutput(self.videoOutput)
            }

            if let connection = self.videoOutput.connection(with: .video) {
                connection.videoOrientation = .portrait
                connection.isVideoMirrored = false
            }

            self.captureSession.commitConfiguration()
            self.captureSession.startRunning()
            DispatchQueue.main.async {
                self.statusLabel.text = "ASCII LIVE"
                self.showToast("Native camera ready")
                self.refreshLensControls(for: device)
                self.updateCameraDependentControls()
            }
        }
    }

    private func preferredCamera(position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        let types: [AVCaptureDevice.DeviceType]
        if position == .back {
            types = [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]
        } else {
            types = [.builtInTrueDepthCamera, .builtInWideAngleCamera]
        }
        for type in types {
            if let device = AVCaptureDevice.default(type, for: .video, position: position) {
                return device
            }
        }
        return nil
    }

    private func nativeLensFactors(for device: AVCaptureDevice) -> [(label: CGFloat, zoom: CGFloat)] {
        let base: CGFloat = (device.deviceType == .builtInTripleCamera || device.deviceType == .builtInDualWideCamera) ? 0.5 : 1
        let switchFactors = device.virtualDeviceSwitchOverVideoZoomFactors.map { CGFloat(truncating: $0) }
        return ([CGFloat(1)] + switchFactors).map { (label: base * $0, zoom: $0) }
    }

    private func refreshLensControls(for device: AVCaptureDevice) {
        lensStack.arrangedSubviews.forEach {
            lensStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        let factors = nativeLensFactors(for: device)
        factors.forEach { option in
            let button = UIButton(type: .system)
            button.setTitle(zoomTitle(option.label), for: .normal)
            button.titleLabel?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
            button.tintColor = abs(option.zoom - selectedZoomFactor) < 0.05 ? .white : .black
            button.backgroundColor = abs(option.zoom - selectedZoomFactor) < 0.05
                ? .black
                : .white
            button.layer.borderWidth = 1.5
            button.layer.borderColor = UIColor.black.cgColor
            button.widthAnchor.constraint(equalToConstant: 36).isActive = true
            button.heightAnchor.constraint(equalToConstant: 32).isActive = true
            button.addAction(UIAction { [weak self] _ in self?.selectLensZoom(option.zoom) }, for: .touchUpInside)
            lensStack.addArrangedSubview(button)
        }
    }

    private func zoomTitle(_ factor: CGFloat) -> String {
        factor == floor(factor) ? "\(Int(factor))×" : String(format: "%.1f×", factor)
    }

    private func selectLensZoom(_ factor: CGFloat) {
        guard !isRecording else {
            showToast("Stop recording to change lens")
            return
        }
        selectedZoomFactor = factor
        if let device = cameraDevice { refreshLensControls(for: device) }
        cameraQueue.async { [weak self] in
            guard let device = self?.cameraDevice else { return }
            do {
                try device.lockForConfiguration()
                device.videoZoomFactor = min(max(factor, device.minAvailableVideoZoomFactor), device.maxAvailableVideoZoomFactor)
                device.unlockForConfiguration()
            } catch {
                DispatchQueue.main.async { self?.showToast("Lens unavailable") }
            }
        }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    @objc private func switchCamera() {
        guard !isRecording else {
            showToast("Stop recording to switch camera")
            return
        }
        cameraSwitchButton.isEnabled = false
        let newPosition: AVCaptureDevice.Position = cameraPosition == .back ? .front : .back
        cameraQueue.async { [weak self] in
            guard let self, let device = self.preferredCamera(position: newPosition),
                  let newInput = try? AVCaptureDeviceInput(device: device) else {
                DispatchQueue.main.async {
                    self?.cameraSwitchButton.isEnabled = true
                    self?.showToast("Camera unavailable")
                }
                return
            }

            self.captureSession.beginConfiguration()
            if let oldInput = self.cameraInput { self.captureSession.removeInput(oldInput) }
            guard self.captureSession.canAddInput(newInput) else {
                if let oldInput = self.cameraInput { self.captureSession.addInput(oldInput) }
                self.captureSession.commitConfiguration()
                DispatchQueue.main.async {
                    self.cameraSwitchButton.isEnabled = true
                    self.showToast("Camera unavailable")
                }
                return
            }
            self.captureSession.addInput(newInput)
            self.cameraInput = newInput
            self.cameraDevice = device
            self.cameraPosition = newPosition
            self.selectedZoomFactor = 1
            if let connection = self.videoOutput.connection(with: .video) {
                connection.videoOrientation = .portrait
                connection.isVideoMirrored = newPosition == .front
            }
            self.captureSession.commitConfiguration()

            DispatchQueue.main.async {
                self.cameraSwitchButton.isEnabled = true
                self.refreshLensControls(for: device)
                self.updateCameraDependentControls()
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        }
    }

    private func updateCameraDependentControls() {
        flashButton.isHidden = captureMode == .video || cameraPosition == .front || cameraDevice?.hasTorch != true
        recordTimeLabel.isHidden = captureMode == .photo
    }

    private func showPermissionState() {
        statusLabel.text = "CAMERA BLOCKED"
        let symbol = UIImage(systemName: "camera.fill")
        previewImageView.image = placeholderImage(symbol: symbol, title: "Camera Permission")
        showToast("Enable Camera in Settings")
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        guard now - lastRenderTime > 1.0 / 6.0 else { return }
        guard previewUpdateGate.wait(timeout: .now()) == .success else { return }
        lastRenderTime = now

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            previewUpdateGate.signal()
            return
        }

        let rendered: (filtered: UIImage, raw: UIImage?)? = autoreleasepool {
            let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
            guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return nil }
            let filtered = renderASCIIImage(from: cgImage, timestamp: now)
            let raw = (isRawPreviewVisible || keepOriginalMedia || isRecording) ? UIImage(cgImage: cgImage) : nil
            return (filtered, raw)
        }
        guard let rendered else {
            previewUpdateGate.signal()
            return
        }

        if isRecording {
            recorder?.append(image: rendered.filtered)
            if let raw = rendered.raw { originalRecorder?.append(image: raw) }
        }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lastRenderedImage = rendered.filtered
            if self.keepOriginalMedia { self.lastOriginalImage = rendered.raw }
            self.previewImageView.image = rendered.filtered
            if self.isRawPreviewVisible {
                self.rawPreviewImageView.image = rendered.raw.map { image in
                    UIGraphicsImageRenderer(size: CGSize(width: 76, height: 104)).image { _ in
                        image.draw(in: CGRect(x: 0, y: 0, width: 76, height: 104))
                    }
                }
            }
            self.previewUpdateGate.signal()
        }
    }

    private func renderRawThumbnail(from cgImage: CGImage) -> UIImage {
        let size = CGSize(width: 76, height: 104)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            UIImage(cgImage: cgImage).draw(in: CGRect(origin: .zero, size: size))
        }
    }

    private func renderASCIIImage(from cgImage: CGImage, timestamp: TimeInterval) -> UIImage {
        let outputSize = CGSize(width: 360, height: 490)
        let cell = max(10, cellPointSize * outputSize.width / 720)
        let columns = max(18, Int(outputSize.width / cell))
        let rows = max(24, Int(outputSize.height / cell))
        let samples = downsample(cgImage: cgImage, columns: columns, rows: rows, outputSize: outputSize)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: outputSize, format: format).image { context in
            UIColor.black.setFill()
            context.fill(CGRect(origin: .zero, size: outputSize))

            switch currentStyle {
            case .characters:
                drawCharacters(samples, cell: cell)
            case .dither:
                drawDither(samples, cell: cell)
            case .block:
                drawBlock(samples, cell: cell)
            case .dots:
                drawDots(samples, cell: cell)
            case .mixed:
                drawMixed(samples, cell: cell)
            case .pixelArt:
                drawPixelArt(samples, cell: cell)
            case .mosaic:
                drawMosaic(samples, cell: cell)
            case .lego:
                drawLego(samples, cell: cell)
            case .cross:
                drawCross(samples, cell: cell)
            case .diamond:
                drawDiamond(samples, cell: cell)
            case .lines:
                drawLines(samples, cell: cell)
            case .diagonal:
                drawDiagonal(samples, cell: cell)
            case .braille:
                drawBraille(samples, columns: columns, rows: rows, cell: cell)
            case .voxel:
                drawVoxel(samples, cell: cell)
            case .disco:
                drawDisco(samples, cell: cell, timestamp: timestamp)
            }

            if originalLayerEnabled {
                UIImage(cgImage: cgImage).draw(
                    in: CGRect(origin: .zero, size: outputSize),
                    blendMode: .normal,
                    alpha: originalLayerOpacity / 100
                )
            }
            drawPostFX(in: context.cgContext, size: outputSize)
        }
    }

    private func downsample(cgImage: CGImage, columns: Int, rows: Int, outputSize: CGSize) -> [PixelSample] {
        var raw = [UInt8](repeating: 0, count: columns * rows * 4)
        raw.withUnsafeMutableBytes { pointer in
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
            let bitmapContext = CGContext(
                data: pointer.baseAddress,
                width: columns,
                height: rows,
                bitsPerComponent: 8,
                bytesPerRow: columns * 4,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            )
            bitmapContext?.interpolationQuality = .low
            bitmapContext?.draw(cgImage, in: CGRect(x: 0, y: 0, width: columns, height: rows))
        }

        var samples: [PixelSample] = []
        samples.reserveCapacity(columns * rows)
        let cellWidth = outputSize.width / CGFloat(columns)
        let cellHeight = outputSize.height / CGFloat(rows)

        for row in 0..<rows {
            for col in 0..<columns {
                let index = (row * columns + col) * 4
                let sourceRed = CGFloat(raw[index]) / 255
                let sourceGreen = CGFloat(raw[index + 1]) / 255
                let sourceBlue = CGFloat(raw[index + 2]) / 255
                let gray = sourceRed * 0.299 + sourceGreen * 0.587 + sourceBlue * 0.114
                let saturation = saturationPercent / 100
                let contrast = contrastPercent / 100
                let brightness = brightnessPercent / 100
                let red = clamp((gray + (sourceRed - gray) * saturation - 0.5) * contrast + 0.5 + brightness)
                let green = clamp((gray + (sourceGreen - gray) * saturation - 0.5) * contrast + 0.5 + brightness)
                let blue = clamp((gray + (sourceBlue - gray) * saturation - 0.5) * contrast + 0.5 + brightness)
                let luma = min(1, max(0, red * 0.2126 + green * 0.7152 + blue * 0.0722))
                let color = makeInk(red: red, green: green, blue: blue, luma: luma)
                samples.append(
                    PixelSample(
                        col: col,
                        row: row,
                        rect: CGRect(
                            x: CGFloat(col) * cellWidth,
                            y: CGFloat(row) * cellHeight,
                            width: cellWidth,
                            height: cellHeight
                        ),
                        luma: luma,
                        color: color
                    )
                )
            }
        }

        return samples
    }

    private func makeInk(red: CGFloat, green: CGFloat, blue: CGFloat, luma: CGFloat) -> UIColor {
        if isColorEnabled {
            return UIColor(red: red, green: green, blue: blue, alpha: 1)
        }

        return UIColor(
            red: monochromeColor.rgba.red * (0.18 + luma * 0.82),
            green: monochromeColor.rgba.green * (0.18 + luma * 0.82),
            blue: monochromeColor.rgba.blue * (0.18 + luma * 0.82),
            alpha: 1
        )
    }

    private func drawCharacters(_ samples: [PixelSample], cell: CGFloat) {
        let density = Array(" .'`^\",:;Il!i><~+_-?][}{1)(|\\/tfjrxnuvczXYUJCLQ0OZmwqpdbkhao*#MW&8%B@$")
        guard let columns = samples.last.map({ $0.col + 1 }), columns > 0 else { return }

        let font = UIFont.monospacedSystemFont(ofSize: cell * 1.08, weight: .semibold)
        let glyphWidth = ("M" as NSString).size(withAttributes: [.font: font]).width
        let tracking = max(0, samples[0].rect.width - glyphWidth)

        for start in stride(from: 0, to: samples.count, by: columns) {
            let end = min(start + columns, samples.count)
            let rowSamples = samples[start..<end]
            let characters = rowSamples.map { sample in
                density[Int(sample.luma * CGFloat(density.count - 1))]
            }
            let line = NSMutableAttributedString(
                string: String(characters),
                attributes: [.font: font, .kern: tracking]
            )

            for (offset, sample) in rowSamples.enumerated() {
                line.addAttribute(.foregroundColor, value: sample.color, range: NSRange(location: offset, length: 1))
            }
            line.draw(at: CGPoint(x: rowSamples.first?.rect.minX ?? 0, y: rowSamples.first?.rect.minY ?? 0))
        }
    }

    private func drawDither(_ samples: [PixelSample], cell: CGFloat) {
        let bayer: [[CGFloat]] = [
            [0, 8, 2, 10],
            [12, 4, 14, 6],
            [3, 11, 1, 9],
            [15, 7, 13, 5]
        ]
        samples.forEach { sample in
            let threshold = (bayer[sample.row % 4][sample.col % 4] + 0.5) / 16
            if sample.luma + (threshold - 0.5) * (ditherPercent / 100) > 0.46 {
                sample.color.setFill()
                UIRectFill(sample.rect)
            }
        }
    }

    private func drawBlock(_ samples: [PixelSample], cell: CGFloat) {
        let blocks = Array(" ░▒▓█")
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        samples.forEach { sample in
            let index = Int(sample.luma * CGFloat(blocks.count - 1))
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: cell * 1.12, weight: .bold),
                .foregroundColor: sample.color,
                .paragraphStyle: paragraph
            ]
            String(blocks[index]).draw(in: sample.rect, withAttributes: attrs)
        }
    }

    private func drawDots(_ samples: [PixelSample], cell: CGFloat) {
        samples.forEach { sample in
            sample.color.setFill()
            let radius = sample.rect.width * (0.08 + sample.luma * 0.42)
            UIBezierPath(ovalIn: CGRect(
                x: sample.rect.midX - radius,
                y: sample.rect.midY - radius,
                width: radius * 2,
                height: radius * 2
            )).fill()
        }
    }

    private func drawMixed(_ samples: [PixelSample], cell: CGFloat) {
        samples.forEach { sample in
            switch (sample.col + sample.row) % 3 {
            case 0:
                drawDots([sample], cell: cell)
            case 1:
                sample.color.setStroke()
                let path = UIBezierPath()
                path.lineWidth = max(1, cell * 0.1)
                path.move(to: CGPoint(x: sample.rect.minX + cell * 0.18, y: sample.rect.midY))
                path.addLine(to: CGPoint(x: sample.rect.maxX - cell * 0.18, y: sample.rect.midY))
                path.stroke()
            default:
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedSystemFont(ofSize: cell * 0.9, weight: .bold),
                    .foregroundColor: sample.color
                ]
                let char = sample.luma > 0.55 ? "#" : "+"
                char.draw(at: sample.rect.origin, withAttributes: attrs)
            }
        }
    }

    private func drawPixelArt(_ samples: [PixelSample], cell: CGFloat) {
        samples.forEach { sample in
            quantized(sample.color).setFill()
            UIRectFill(sample.rect)
        }
    }

    private func drawMosaic(_ samples: [PixelSample], cell: CGFloat) {
        samples.forEach { sample in
            sample.color.setFill()
            UIBezierPath(roundedRect: sample.rect.insetBy(dx: cell * 0.08, dy: cell * 0.08), cornerRadius: cell * 0.14).fill()
        }
    }

    private func drawLego(_ samples: [PixelSample], cell: CGFloat) {
        samples.forEach { sample in
            sample.color.withAlphaComponent(0.72).setFill()
            UIBezierPath(roundedRect: sample.rect.insetBy(dx: cell * 0.08, dy: cell * 0.08), cornerRadius: cell * 0.12).fill()
            sample.color.setFill()
            let radius = cell * (0.12 + sample.luma * 0.18)
            UIBezierPath(ovalIn: CGRect(
                x: sample.rect.midX - radius,
                y: sample.rect.midY - radius,
                width: radius * 2,
                height: radius * 2
            )).fill()
        }
    }

    private func drawCross(_ samples: [PixelSample], cell: CGFloat) {
        samples.forEach { sample in
            sample.color.setStroke()
            let length = cell * (0.14 + sample.luma * 0.38)
            let path = UIBezierPath()
            path.lineWidth = max(1, cell * 0.1)
            path.move(to: CGPoint(x: sample.rect.midX - length, y: sample.rect.midY))
            path.addLine(to: CGPoint(x: sample.rect.midX + length, y: sample.rect.midY))
            path.move(to: CGPoint(x: sample.rect.midX, y: sample.rect.midY - length))
            path.addLine(to: CGPoint(x: sample.rect.midX, y: sample.rect.midY + length))
            path.stroke()
        }
    }

    private func drawDiamond(_ samples: [PixelSample], cell: CGFloat) {
        samples.forEach { sample in
            sample.color.setFill()
            let length = cell * (0.12 + sample.luma * 0.42)
            let path = UIBezierPath()
            path.move(to: CGPoint(x: sample.rect.midX, y: sample.rect.midY - length))
            path.addLine(to: CGPoint(x: sample.rect.midX + length, y: sample.rect.midY))
            path.addLine(to: CGPoint(x: sample.rect.midX, y: sample.rect.midY + length))
            path.addLine(to: CGPoint(x: sample.rect.midX - length, y: sample.rect.midY))
            path.close()
            path.fill()
        }
    }

    private func drawLines(_ samples: [PixelSample], cell: CGFloat) {
        samples.forEach { sample in
            sample.color.setStroke()
            let count = max(1, Int(1 + sample.luma * 4))
            for index in 0..<count {
                let y = sample.rect.minY + CGFloat(index + 1) / CGFloat(count + 1) * sample.rect.height
                let path = UIBezierPath()
                path.lineWidth = max(1, cell * 0.05)
                path.move(to: CGPoint(x: sample.rect.minX + cell * 0.16, y: y))
                path.addLine(to: CGPoint(x: sample.rect.maxX - cell * 0.16, y: y))
                path.stroke()
            }
        }
    }

    private func drawDiagonal(_ samples: [PixelSample], cell: CGFloat) {
        samples.forEach { sample in
            sample.color.setStroke()
            let count = sample.luma > 0.68 ? 3 : sample.luma > 0.38 ? 2 : 1
            for index in 0..<count {
                let offset = CGFloat(index - 1) * cell * 0.26
                let path = UIBezierPath()
                path.lineWidth = max(1, cell * 0.06)
                path.move(to: CGPoint(x: sample.rect.minX + cell * 0.12 + offset, y: sample.rect.maxY - cell * 0.14))
                path.addLine(to: CGPoint(x: sample.rect.maxX - cell * 0.14 + offset, y: sample.rect.minY + cell * 0.12))
                path.stroke()
            }
        }
    }

    private func drawBraille(_ samples: [PixelSample], columns: Int, rows: Int, cell: CGFloat) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: cell * 1.7, weight: .regular)
        ]

        for row in stride(from: 0, to: rows - 3, by: 4) {
            for col in stride(from: 0, to: columns - 1, by: 2) {
                var bits = 0
                let map = [
                    (0, 0, 0x01), (0, 1, 0x02), (0, 2, 0x04), (1, 0, 0x08),
                    (1, 1, 0x10), (1, 2, 0x20), (0, 3, 0x40), (1, 3, 0x80)
                ]
                var red: CGFloat = 0
                var green: CGFloat = 0
                var blue: CGFloat = 0
                map.forEach { dx, dy, bit in
                    let sample = samples[(row + dy) * columns + col + dx]
                    var r: CGFloat = 0
                    var g: CGFloat = 0
                    var b: CGFloat = 0
                    var a: CGFloat = 0
                    sample.color.getRed(&r, green: &g, blue: &b, alpha: &a)
                    red += r
                    green += g
                    blue += b
                    if sample.luma > 0.34 { bits |= bit }
                }
                let scalar = UnicodeScalar(0x2800 + bits) ?? UnicodeScalar(0x2800)!
                var brailleAttrs = attrs
                brailleAttrs[.foregroundColor] = UIColor(red: red / 8, green: green / 8, blue: blue / 8, alpha: 1)
                String(Character(scalar)).draw(
                    at: CGPoint(x: CGFloat(col) * cell, y: CGFloat(row) * cell * 0.5),
                    withAttributes: brailleAttrs
                )
            }
        }
    }

    private func drawVoxel(_ samples: [PixelSample], cell: CGFloat) {
        samples.forEach { sample in
            let size = cell * (0.32 + sample.luma * 0.54)
            let x = sample.rect.midX - size / 2
            let y = sample.rect.midY - size / 2
            let depth = cell * 0.22

            sample.color.withAlphaComponent(0.48).setFill()
            let top = UIBezierPath()
            top.move(to: CGPoint(x: x + depth, y: y - depth))
            top.addLine(to: CGPoint(x: x + size + depth, y: y - depth))
            top.addLine(to: CGPoint(x: x + size, y: y))
            top.addLine(to: CGPoint(x: x, y: y))
            top.close()
            top.fill()

            sample.color.withAlphaComponent(0.66).setFill()
            let side = UIBezierPath()
            side.move(to: CGPoint(x: x + size, y: y))
            side.addLine(to: CGPoint(x: x + size + depth, y: y - depth))
            side.addLine(to: CGPoint(x: x + size + depth, y: y + size - depth))
            side.addLine(to: CGPoint(x: x + size, y: y + size))
            side.close()
            side.fill()

            sample.color.setFill()
            UIRectFill(CGRect(x: x, y: y, width: size, height: size))
        }
    }

    private func drawDisco(_ samples: [PixelSample], cell: CGFloat, timestamp: TimeInterval) {
        samples.forEach { sample in
            let hue = CGFloat((sample.col * 19 + sample.row * 31) % 360) / 360 + CGFloat(timestamp.truncatingRemainder(dividingBy: 4)) / 4
            UIColor(hue: hue.truncatingRemainder(dividingBy: 1), saturation: 0.95, brightness: 0.28 + sample.luma * 0.68, alpha: 1).setFill()
            let radius = sample.rect.width * (0.08 + sample.luma * 0.42)
            UIBezierPath(ovalIn: CGRect(
                x: sample.rect.midX - radius,
                y: sample.rect.midY - radius,
                width: radius * 2,
                height: radius * 2
            )).fill()
        }
    }

    private func drawPostFX(in context: CGContext, size: CGSize) {
        context.saveGState()
        for y in stride(from: CGFloat(0), through: size.height, by: 4) {
            UIColor(white: 1, alpha: 0.035).setFill()
            context.fill(CGRect(x: 0, y: y, width: size.width, height: 1))
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let colors = [
            UIColor.clear.cgColor,
            UIColor.black.withAlphaComponent(0.58).cgColor
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 1]) {
            context.drawRadialGradient(
                gradient,
                startCenter: CGPoint(x: size.width / 2, y: size.height / 2),
                startRadius: size.height * 0.16,
                endCenter: CGPoint(x: size.width / 2, y: size.height / 2),
                endRadius: size.height * 0.72,
                options: []
            )
        }
        context.restoreGState()
    }

    private func quantized(_ color: UIColor) -> UIColor {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        let snap: (CGFloat) -> CGFloat = { value in
            let levels: [CGFloat] = [0.08, 0.28, 0.52, 0.78, 0.96]
            return levels.min(by: { abs($0 - value) < abs($1 - value) }) ?? value
        }
        return UIColor(red: snap(r), green: snap(g), blue: snap(b), alpha: 1)
    }

    @objc private func modeChanged() {
        setCaptureMode(modeControl.selectedSegmentIndex == 0 ? .photo : .video)
    }

    private func updateFlashMenu() {
        flashButton.setImage(UIImage(systemName: flashMode.symbolName), for: .normal)
        flashButton.accessibilityLabel = "Flash, \(flashMode.title)"
        flashButton.menu = UIMenu(
            title: "Flash",
            children: CameraFlashMode.allCases.map { mode in
                UIAction(
                    title: mode.title,
                    image: UIImage(systemName: mode.symbolName),
                    state: mode == flashMode ? .on : .off
                ) { [weak self] _ in
                    self?.flashMode = mode
                    self?.updateFlashMenu()
                    UISelectionFeedbackGenerator().selectionChanged()
                }
            }
        )
    }

    private func updateShutterAppearance() {
        if captureMode == .video {
            shutterButton.backgroundColor = isRecording ? UIColor(white: 0.35, alpha: 1) : .black
        } else {
            shutterButton.backgroundColor = .white
        }
    }

    @objc private func shutterPressed() {
        guard !isSavingVideo else {
            showToast("Saving video")
            return
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        switch captureMode {
        case .photo:
            captureFilteredPhoto()
        case .video:
            isRecording ? stopVideoRecording() : startVideoRecording()
        }
    }

    private func captureFilteredPhoto() {
        guard flashMode != .off else {
            savePhoto()
            return
        }

        shutterButton.isEnabled = false
        cameraQueue.async { [weak self] in
            guard let self, let device = self.cameraDevice, device.hasTorch else {
                DispatchQueue.main.async {
                    self?.shutterButton.isEnabled = true
                    self?.showToast("Flash unavailable")
                    self?.savePhoto()
                }
                return
            }

            let shouldIlluminate: Bool
            if self.flashMode == .on {
                shouldIlluminate = true
            } else {
                let range = device.activeFormat.maxISO - device.activeFormat.minISO
                shouldIlluminate = device.iso > device.activeFormat.minISO + range * 0.25
            }

            guard shouldIlluminate else {
                DispatchQueue.main.async {
                    self.shutterButton.isEnabled = true
                    self.savePhoto()
                }
                return
            }

            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                try device.setTorchModeOn(level: 1)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                    self?.savePhoto()
                    self?.shutterButton.isEnabled = true
                    self?.cameraQueue.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                        guard let device = self?.cameraDevice, device.hasTorch else { return }
                        try? device.lockForConfiguration()
                        device.torchMode = .off
                        device.unlockForConfiguration()
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    self.shutterButton.isEnabled = true
                    self.showToast("Flash unavailable")
                    self.savePhoto()
                }
            }
        }
    }

    private func savePhoto() {
        guard let image = lastRenderedImage else {
            showToast("No frame yet")
            return
        }

        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { self?.showToast("Photo access denied") }
                return
            }
            let original = self?.keepOriginalMedia == true ? self?.lastOriginalImage : nil
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
                if let original {
                    PHAssetChangeRequest.creationRequestForAsset(from: original)
                }
            }) { success, error in
                DispatchQueue.main.async {
                    let message = original == nil ? "Filtered photo saved" : "Original + filtered photos saved"
                    self?.showToast(success ? message : (error?.localizedDescription ?? "Save failed"))
                }
            }
        }
    }

    private func startVideoRecording() {
        guard let image = lastRenderedImage else {
            showToast("No frame yet")
            return
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ascii-cam-\(Int(Date().timeIntervalSince1970)).mp4")
        do {
            recorder = try FilteredVideoRecorder(outputURL: url, size: image.size)
            if keepOriginalMedia, let original = lastOriginalImage {
                let rawURL = FileManager.default.temporaryDirectory.appendingPathComponent("ascii-cam-original-\(Int(Date().timeIntervalSince1970)).mp4")
                originalRecorder = try FilteredVideoRecorder(outputURL: rawURL, size: original.size)
            } else {
                originalRecorder = nil
            }
            isRecording = true
            recordingStartedAt = Date()
            recordTimeLabel.text = "00:00"
            statusLabel.text = "RECORDING"
            updateShutterAppearance()
            recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
                self?.updateRecordingTime()
            }
            showToast("Recording filtered video")
        } catch {
            recorder = nil
            originalRecorder = nil
            showToast(error.localizedDescription)
        }
    }

    private func stopVideoRecording() {
        guard let activeRecorder = recorder else { return }
        let activeOriginalRecorder = originalRecorder
        isRecording = false
        isSavingVideo = true
        shutterButton.isEnabled = false
        shutterButton.alpha = 0.55
        updateShutterAppearance()
        statusLabel.text = "SAVING VIDEO"
        recordingTimer?.invalidate()
        recordingTimer = nil

        activeRecorder.finish { [weak self] result in
            guard let self else { return }
            let finish: (Result<URL, Error>, URL?) -> Void = { [weak self] filteredResult, originalURL in
                guard let self else { return }
                DispatchQueue.main.async {
                    self.recordTimeLabel.text = "00:00"
                    self.statusLabel.text = "ASCII LIVE"
                    self.isSavingVideo = false
                    self.shutterButton.isEnabled = true
                    self.shutterButton.alpha = 1
                    self.recorder = nil
                    self.originalRecorder = nil
                }
                switch filteredResult {
                case .success(let filteredURL):
                    self.saveVideosToLibrary(filteredURL: filteredURL, originalURL: originalURL)
                case .failure(let error):
                    DispatchQueue.main.async { self.showToast(error.localizedDescription) }
                }
            }
            if let activeOriginalRecorder {
                activeOriginalRecorder.finish { rawResult in
                    switch rawResult {
                    case .success(let url): finish(result, url)
                    case .failure: finish(result, nil)
                    }
                }
            } else {
                finish(result, nil)
            }
        }
    }

    private func saveVideosToLibrary(filteredURL: URL, originalURL: URL?) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { self?.showToast("Photo access denied") }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: filteredURL)
                if let originalURL {
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: originalURL)
                }
            }) { success, error in
                try? FileManager.default.removeItem(at: filteredURL)
                if let originalURL { try? FileManager.default.removeItem(at: originalURL) }
                DispatchQueue.main.async {
                    let message = originalURL == nil ? "Filtered video saved" : "Original + filtered videos saved"
                    self?.showToast(success ? message : (error?.localizedDescription ?? "Save failed"))
                }
            }
        }
    }

    private func updateRecordingTime() {
        let elapsed = Int(Date().timeIntervalSince(recordingStartedAt))
        recordTimeLabel.text = String(format: "%02d:%02d", elapsed / 60, elapsed % 60)
    }

    @objc private func showStyleSheet() {
        let sheet = StyleSheetViewController(
            styles: ASCIIStyle.allCases,
            selectedStyle: currentStyle,
            theme: currentTheme,
            colorEnabled: isColorEnabled,
            monochromeColor: monochromeColor,
            cellSize: Float(cellPointSize),
            contrast: Float(contrastPercent),
            brightness: Float(brightnessPercent),
            dither: Float(ditherPercent),
            saturation: Float(saturationPercent),
            originalLayerEnabled: originalLayerEnabled,
            originalLayerOpacity: Float(originalLayerOpacity)
        )
        sheet.delegate = self
        if let presentation = sheet.sheetPresentationController {
            if #available(iOS 16.0, *) {
                let compactID = UISheetPresentationController.Detent.Identifier("ascii-cam-compact")
                let compact = UISheetPresentationController.Detent.custom(identifier: compactID) { context in
                    min(240, max(220, context.maximumDetentValue * 0.27))
                }
                presentation.detents = [compact]
                presentation.selectedDetentIdentifier = compactID
                presentation.largestUndimmedDetentIdentifier = compactID
            } else {
                presentation.detents = [.medium()]
                presentation.largestUndimmedDetentIdentifier = .medium
            }
            presentation.prefersGrabberVisible = true
            presentation.prefersScrollingExpandsWhenScrolledToEdge = false
            presentation.prefersEdgeAttachedInCompactHeight = true
            presentation.widthFollowsPreferredContentSizeWhenEdgeAttached = true
            presentation.preferredCornerRadius = currentTheme == .retroOS ? 4 : 0
        }
        present(sheet, animated: true)
    }

    @objc private func showSettings() {
        let settings = RetroSettingsViewController(theme: currentTheme, keepOriginalMedia: keepOriginalMedia)
        settings.onChange = { [weak self] enabled in
            self?.keepOriginalMedia = enabled
            if !enabled { self?.lastOriginalImage = nil }
            UserDefaults.standard.set(enabled, forKey: "asciiCamKeepOriginalMedia")
        }
        settings.modalPresentationStyle = .overFullScreen
        settings.modalTransitionStyle = .crossDissolve
        present(settings, animated: true)
    }

    @objc private func showImportComingSoon() {
        showToast("Native media import next")
    }

    private func showToast(_ message: String) {
        toastLabel.text = "  \(message)  "
        UIView.animate(withDuration: 0.18) {
            self.toastLabel.alpha = 1
        } completion: { _ in
            UIView.animate(withDuration: 0.22, delay: 1.7, options: []) {
                self.toastLabel.alpha = 0
            }
        }
    }

    private func placeholderImage(symbol: UIImage?, title: String) -> UIImage {
        let size = CGSize(width: 720, height: 980)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            UIColor.black.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            UIColor(red: 0.92, green: 0.73, blue: 0.35, alpha: 1).setFill()
            title.draw(
                in: CGRect(x: 0, y: size.height / 2 - 18, width: size.width, height: 36),
                withAttributes: [
                    .font: UIFont.monospacedSystemFont(ofSize: 24, weight: .semibold),
                    .foregroundColor: UIColor(red: 0.92, green: 0.73, blue: 0.35, alpha: 1),
                    .paragraphStyle: Self.centeredParagraph()
                ]
            )
            symbol?.withTintColor(.white, renderingMode: .alwaysOriginal).draw(in: CGRect(x: size.width / 2 - 24, y: size.height / 2 - 82, width: 48, height: 48))
        }
    }

    private func clamp(_ value: CGFloat) -> CGFloat {
        min(1, max(0, value))
    }

    private static func centeredParagraph() -> NSMutableParagraphStyle {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        return paragraph
    }
}

private func centeredParagraph() -> NSMutableParagraphStyle {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    return paragraph
}

private extension UIColor {
    var rgba: (red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return (red, green, blue, alpha)
    }
}

extension NativeCameraViewController: StyleSheetViewControllerDelegate {
    func styleSheet(_ controller: StyleSheetViewController, didSelect style: ASCIIStyle) {
        selectStyle(style)
    }

    func styleSheet(_ controller: StyleSheetViewController, didChangeColorEnabled enabled: Bool) {
        isColorEnabled = enabled
    }

    func styleSheet(_ controller: StyleSheetViewController, didChangeMonochromeColor color: UIColor) {
        monochromeColor = color
    }

    func styleSheet(_ controller: StyleSheetViewController, didChangeCellSize size: Float) {
        cellPointSize = CGFloat(size)
    }

    func styleSheet(_ controller: StyleSheetViewController, didChangeContrast value: Float) {
        contrastPercent = CGFloat(value)
    }

    func styleSheet(_ controller: StyleSheetViewController, didChangeBrightness value: Float) {
        brightnessPercent = CGFloat(value)
    }

    func styleSheet(_ controller: StyleSheetViewController, didChangeDither value: Float) {
        ditherPercent = CGFloat(value)
    }

    func styleSheet(_ controller: StyleSheetViewController, didChangeSaturation value: Float) {
        saturationPercent = CGFloat(value)
    }

    func styleSheet(_ controller: StyleSheetViewController, didChangeOriginalLayerEnabled enabled: Bool) {
        originalLayerEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "asciiCamOriginalLayerEnabled")
    }

    func styleSheet(_ controller: StyleSheetViewController, didChangeOriginalLayerOpacity value: Float) {
        originalLayerOpacity = CGFloat(value)
        UserDefaults.standard.set(Double(value), forKey: "asciiCamOriginalLayerOpacity")
    }

    func styleSheetDidResetTuning(_ controller: StyleSheetViewController) {
        isColorEnabled = true
        monochromeColor = UIColor(red: 0.95, green: 0.64, blue: 0.18, alpha: 1)
        cellPointSize = 12
        contrastPercent = 118
        brightnessPercent = 0
        ditherPercent = 64
        saturationPercent = 118
        originalLayerEnabled = true
        originalLayerOpacity = 30
        UserDefaults.standard.set(true, forKey: "asciiCamOriginalLayerEnabled")
        UserDefaults.standard.set(30.0, forKey: "asciiCamOriginalLayerOpacity")
    }
}

protocol StyleSheetViewControllerDelegate: AnyObject {
    func styleSheet(_ controller: StyleSheetViewController, didSelect style: ASCIIStyle)
    func styleSheet(_ controller: StyleSheetViewController, didChangeColorEnabled enabled: Bool)
    func styleSheet(_ controller: StyleSheetViewController, didChangeMonochromeColor color: UIColor)
    func styleSheet(_ controller: StyleSheetViewController, didChangeCellSize size: Float)
    func styleSheet(_ controller: StyleSheetViewController, didChangeContrast value: Float)
    func styleSheet(_ controller: StyleSheetViewController, didChangeBrightness value: Float)
    func styleSheet(_ controller: StyleSheetViewController, didChangeDither value: Float)
    func styleSheet(_ controller: StyleSheetViewController, didChangeSaturation value: Float)
    func styleSheet(_ controller: StyleSheetViewController, didChangeOriginalLayerEnabled enabled: Bool)
    func styleSheet(_ controller: StyleSheetViewController, didChangeOriginalLayerOpacity value: Float)
    func styleSheetDidResetTuning(_ controller: StyleSheetViewController)
}

final class RetroSettingsViewController: UIViewController {
    var onChange: ((Bool) -> Void)?
    private let theme: AppTheme
    private let initialValue: Bool

    init(theme: AppTheme, keepOriginalMedia: Bool) {
        self.theme = theme
        self.initialValue = keepOriginalMedia
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.36)
        let colors = theme.colors
        let window = UIView()
        window.translatesAutoresizingMaskIntoConstraints = false
        window.backgroundColor = colors.window
        window.layer.borderWidth = theme == .retroOS ? 1 : 2
        window.layer.borderColor = colors.ink.cgColor
        window.layer.cornerRadius = theme == .retroOS ? 4 : 0
        window.layer.shadowColor = UIColor.black.cgColor
        window.layer.shadowOpacity = 0.45
        window.layer.shadowRadius = 0
        window.layer.shadowOffset = CGSize(width: 5, height: 5)
        view.addSubview(window)

        let titleBar = ClassicWindowTitleBarView(title: "SETTINGS")
        titleBar.theme = theme
        titleBar.translatesAutoresizingMaskIntoConstraints = false
        window.addSubview(titleBar)

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "KEEP ORIGINAL MEDIA"
        label.textColor = colors.ink
        label.font = .monospacedSystemFont(ofSize: 13, weight: .bold)
        label.numberOfLines = 2
        window.addSubview(label)

        let toggle = UISwitch()
        toggle.translatesAutoresizingMaskIntoConstraints = false
        toggle.isOn = initialValue
        toggle.onTintColor = colors.accent
        toggle.tintColor = colors.ink
        toggle.layer.borderWidth = 1
        toggle.layer.borderColor = colors.ink.cgColor
        toggle.layer.cornerRadius = 16
        toggle.addAction(UIAction { [weak self] action in
            guard let toggle = action.sender as? UISwitch else { return }
            self?.onChange?(toggle.isOn)
            UISelectionFeedbackGenerator().selectionChanged()
        }, for: .valueChanged)
        window.addSubview(toggle)

        let note = UILabel()
        note.translatesAutoresizingMaskIntoConstraints = false
        note.text = "Save the original and filtered photo or video as separate items."
        note.textColor = colors.ink.withAlphaComponent(0.72)
        note.font = .monospacedSystemFont(ofSize: 10, weight: .regular)
        note.numberOfLines = 3
        window.addSubview(note)

        let done = UIButton(type: .system)
        done.translatesAutoresizingMaskIntoConstraints = false
        done.setTitle("OK", for: .normal)
        done.titleLabel?.font = .monospacedSystemFont(ofSize: 13, weight: .bold)
        done.tintColor = colors.ink
        done.backgroundColor = colors.panel
        done.layer.borderWidth = 2
        done.layer.borderColor = colors.ink.cgColor
        done.layer.cornerRadius = theme == .retroOS ? 3 : 0
        done.addTarget(self, action: #selector(close), for: .touchUpInside)
        window.addSubview(done)

        NSLayoutConstraint.activate([
            window.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            window.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            window.widthAnchor.constraint(equalToConstant: 326),
            window.heightAnchor.constraint(equalToConstant: 190),
            titleBar.leadingAnchor.constraint(equalTo: window.leadingAnchor),
            titleBar.trailingAnchor.constraint(equalTo: window.trailingAnchor),
            titleBar.topAnchor.constraint(equalTo: window.topAnchor),
            titleBar.heightAnchor.constraint(equalToConstant: 32),
            label.leadingAnchor.constraint(equalTo: window.leadingAnchor, constant: 16),
            label.topAnchor.constraint(equalTo: titleBar.bottomAnchor, constant: 18),
            label.trailingAnchor.constraint(lessThanOrEqualTo: toggle.leadingAnchor, constant: -12),
            toggle.trailingAnchor.constraint(equalTo: window.trailingAnchor, constant: -16),
            toggle.centerYAnchor.constraint(equalTo: label.centerYAnchor),
            note.leadingAnchor.constraint(equalTo: label.leadingAnchor),
            note.trailingAnchor.constraint(equalTo: window.trailingAnchor, constant: -16),
            note.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 12),
            done.trailingAnchor.constraint(equalTo: window.trailingAnchor, constant: -16),
            done.bottomAnchor.constraint(equalTo: window.bottomAnchor, constant: -14),
            done.widthAnchor.constraint(equalToConstant: 72),
            done.heightAnchor.constraint(equalToConstant: 32)
        ])
    }

    @objc private func close() { dismiss(animated: true) }
}

final class RetroThemePickerViewController: UIViewController {
    var onSelect: ((AppTheme) -> Void)?
    private let selectedTheme: AppTheme

    init(selectedTheme: AppTheme) {
        self.selectedTheme = selectedTheme
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.36)
        let colors = selectedTheme.colors
        let window = UIView()
        window.translatesAutoresizingMaskIntoConstraints = false
        window.backgroundColor = colors.window
        window.layer.borderWidth = selectedTheme == .retroOS ? 1 : 2
        window.layer.borderColor = colors.ink.cgColor
        window.layer.cornerRadius = selectedTheme == .retroOS ? 4 : 0
        window.layer.shadowColor = UIColor.black.cgColor
        window.layer.shadowOpacity = 0.45
        window.layer.shadowRadius = 0
        window.layer.shadowOffset = CGSize(width: 5, height: 5)
        view.addSubview(window)

        let titleBar = ClassicWindowTitleBarView(title: "SELECT THEME")
        titleBar.theme = selectedTheme
        titleBar.translatesAutoresizingMaskIntoConstraints = false
        window.addSubview(titleBar)

        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = selectedTheme == .inkScreen ? 0 : 4
        window.addSubview(stack)
        AppTheme.allCases.forEach { theme in
            let button = UIButton(type: .system)
            button.contentHorizontalAlignment = .left
            button.setTitle("  \(theme == selectedTheme ? "◆" : "◇")  \(theme.title)", for: .normal)
            button.titleLabel?.font = .monospacedSystemFont(ofSize: 15, weight: .bold)
            button.tintColor = colors.ink
            button.backgroundColor = theme == selectedTheme ? colors.accent.withAlphaComponent(0.3) : colors.window
            button.layer.borderWidth = 1
            button.layer.borderColor = colors.ink.cgColor
            button.layer.cornerRadius = selectedTheme == .retroOS ? 3 : 0
            button.heightAnchor.constraint(equalToConstant: 44).isActive = true
            button.addAction(UIAction { [weak self] _ in self?.onSelect?(theme) }, for: .touchUpInside)
            stack.addArrangedSubview(button)
        }

        let dismissTap = UITapGestureRecognizer(target: self, action: #selector(close))
        dismissTap.delegate = self
        view.addGestureRecognizer(dismissTap)
        NSLayoutConstraint.activate([
            window.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            window.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            window.widthAnchor.constraint(equalToConstant: 286),
            titleBar.leadingAnchor.constraint(equalTo: window.leadingAnchor),
            titleBar.trailingAnchor.constraint(equalTo: window.trailingAnchor),
            titleBar.topAnchor.constraint(equalTo: window.topAnchor),
            titleBar.heightAnchor.constraint(equalToConstant: 32),
            stack.leadingAnchor.constraint(equalTo: window.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: window.trailingAnchor, constant: -10),
            stack.topAnchor.constraint(equalTo: titleBar.bottomAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: window.bottomAnchor, constant: -10)
        ])
    }

    @objc private func close() { dismiss(animated: true) }
}

extension RetroThemePickerViewController: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        touch.view === view
    }
}

final class StyleSheetViewController: UIViewController, UIColorPickerViewControllerDelegate {
    private enum TuneParameter: Int, CaseIterable {
        case original, color, cell, contrast, brightness, dither, saturation

        var title: String {
            switch self {
            case .original: return "Original"
            case .color: return "Color"
            case .cell: return "Cell"
            case .contrast: return "Contrast"
            case .brightness: return "Bright"
            case .dither: return "Dither"
            case .saturation: return "Saturate"
            }
        }
    }

    weak var delegate: StyleSheetViewControllerDelegate?

    private let styles: [ASCIIStyle]
    private var selectedStyle: ASCIIStyle
    private let theme: AppTheme
    private let colorSwitch = UISwitch()
    private let originalLayerSwitch = UISwitch()
    private let originalOpacitySlider = UISlider()
    private let cellSlider = UISlider()
    private let contrastSlider = UISlider()
    private let brightnessSlider = UISlider()
    private let ditherSlider = UISlider()
    private let saturationSlider = UISlider()
    private let cellValueLabel = UILabel()
    private let contrastValueLabel = UILabel()
    private let brightnessValueLabel = UILabel()
    private let ditherValueLabel = UILabel()
    private let saturationValueLabel = UILabel()
    private let originalOpacityValueLabel = UILabel()
    private let recommendedColors: [UIColor] = [
        UIColor(red: 0.95, green: 0.64, blue: 0.18, alpha: 1),
        UIColor(red: 0.28, green: 0.88, blue: 0.66, alpha: 1),
        UIColor(red: 0.35, green: 0.76, blue: 0.98, alpha: 1),
        UIColor(red: 0.96, green: 0.38, blue: 0.32, alpha: 1),
        UIColor(red: 0.91, green: 0.89, blue: 0.78, alpha: 1)
    ]
    private var monochromeColor: UIColor
    private let parameterStack = UIStackView()
    private let parameterHost = UIView()
    private var selectedParameter: TuneParameter = .cell

    init(
        styles: [ASCIIStyle],
        selectedStyle: ASCIIStyle,
        theme: AppTheme,
        colorEnabled: Bool,
        monochromeColor: UIColor,
        cellSize: Float,
        contrast: Float,
        brightness: Float,
        dither: Float,
        saturation: Float,
        originalLayerEnabled: Bool,
        originalLayerOpacity: Float
    ) {
        self.styles = styles
        self.selectedStyle = selectedStyle
        self.theme = theme
        self.monochromeColor = monochromeColor
        super.init(nibName: nil, bundle: nil)
        colorSwitch.isOn = colorEnabled
        cellSlider.value = cellSize
        contrastSlider.value = contrast
        brightnessSlider.value = brightness
        ditherSlider.value = dither
        saturationSlider.value = saturation
        originalLayerSwitch.isOn = originalLayerEnabled
        originalOpacitySlider.value = originalLayerOpacity
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = theme.colors.window
        view.layer.borderWidth = theme == .retroOS ? 1 : 2
        view.layer.borderColor = theme.colors.ink.cgColor
        buildSheet()
    }

    private func buildSheet() {
        let title = UILabel()
        title.text = "Tune"
        title.textColor = theme.colors.ink
        title.font = .monospacedSystemFont(ofSize: 20, weight: .black)

        let done = UIButton(type: .system)
        done.setTitle("Done", for: .normal)
        done.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        done.tintColor = theme.colors.ink
        done.backgroundColor = theme.colors.panel
        done.layer.borderWidth = 1
        done.layer.borderColor = theme.colors.ink.cgColor
        done.addTarget(self, action: #selector(close), for: .touchUpInside)

        let header = UIStackView(arrangedSubviews: [title, UIView(), done])
        header.axis = .horizontal
        header.alignment = .center
        header.translatesAutoresizingMaskIntoConstraints = false

        colorSwitch.addTarget(self, action: #selector(colorChanged), for: .valueChanged)
        originalLayerSwitch.addTarget(self, action: #selector(originalLayerChanged), for: .valueChanged)

        configureSlider(cellSlider, minimum: 1, maximum: 28, action: #selector(cellChanged))
        configureSlider(contrastSlider, minimum: 60, maximum: 180, action: #selector(contrastChanged))
        configureSlider(brightnessSlider, minimum: -40, maximum: 40, action: #selector(brightnessChanged))
        configureSlider(ditherSlider, minimum: 0, maximum: 100, action: #selector(ditherChanged))
        configureSlider(saturationSlider, minimum: 0, maximum: 180, action: #selector(saturationChanged))
        configureSlider(originalOpacitySlider, minimum: 0, maximum: 100, action: #selector(originalOpacityChanged))
        updateValueLabels()

        let resetButton = UIButton(type: .system)
        resetButton.setTitle("Reset", for: .normal)
        resetButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        resetButton.tintColor = theme.colors.ink
        resetButton.backgroundColor = theme.colors.panel
        resetButton.layer.borderWidth = 1
        resetButton.layer.borderColor = theme.colors.ink.cgColor
        resetButton.addTarget(self, action: #selector(resetTuning), for: .touchUpInside)
        header.insertArrangedSubview(resetButton, at: 2)

        parameterStack.axis = .horizontal
        parameterStack.spacing = 20
        parameterStack.alignment = .fill
        parameterStack.translatesAutoresizingMaskIntoConstraints = false
        TuneParameter.allCases.forEach { parameterStack.addArrangedSubview(parameterButton(for: $0)) }

        let tabScrollView = UIScrollView()
        tabScrollView.translatesAutoresizingMaskIntoConstraints = false
        tabScrollView.showsHorizontalScrollIndicator = false
        tabScrollView.alwaysBounceHorizontal = true
        tabScrollView.addSubview(parameterStack)

        header.translatesAutoresizingMaskIntoConstraints = false
        parameterHost.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(header)
        view.addSubview(tabScrollView)
        view.addSubview(parameterHost)

        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            header.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            header.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            header.heightAnchor.constraint(equalToConstant: 36),

            tabScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabScrollView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 2),
            tabScrollView.heightAnchor.constraint(equalToConstant: 44),
            parameterStack.leadingAnchor.constraint(equalTo: tabScrollView.contentLayoutGuide.leadingAnchor, constant: 20),
            parameterStack.trailingAnchor.constraint(equalTo: tabScrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            parameterStack.topAnchor.constraint(equalTo: tabScrollView.contentLayoutGuide.topAnchor),
            parameterStack.bottomAnchor.constraint(equalTo: tabScrollView.contentLayoutGuide.bottomAnchor),
            parameterStack.heightAnchor.constraint(equalTo: tabScrollView.frameLayoutGuide.heightAnchor),

            parameterHost.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            parameterHost.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            parameterHost.topAnchor.constraint(equalTo: tabScrollView.bottomAnchor, constant: 8),
            parameterHost.heightAnchor.constraint(equalToConstant: 54)
        ])

        showParameter(selectedParameter)
    }

    private func parameterButton(for parameter: TuneParameter) -> UIButton {
        let button = UIButton(type: .system)
        button.tag = parameter.rawValue
        button.setTitle(parameter.title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        button.backgroundColor = theme.colors.panel
        button.layer.borderWidth = 1
        button.layer.borderColor = theme.colors.ink.cgColor
        button.layer.cornerRadius = theme == .retroOS ? 3 : 0
        button.addTarget(self, action: #selector(parameterTabChanged(_:)), for: .touchUpInside)

        let indicator = UIView()
        indicator.tag = 900
        indicator.backgroundColor = theme.colors.accent
        indicator.layer.cornerRadius = 1
        indicator.translatesAutoresizingMaskIntoConstraints = false
        indicator.isUserInteractionEnabled = false
        button.addSubview(indicator)
        NSLayoutConstraint.activate([
            button.heightAnchor.constraint(equalToConstant: 44),
            indicator.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            indicator.bottomAnchor.constraint(equalTo: button.bottomAnchor, constant: -2),
            indicator.widthAnchor.constraint(equalToConstant: 22),
            indicator.heightAnchor.constraint(equalToConstant: 2)
        ])
        return button
    }

    @objc private func parameterTabChanged(_ sender: UIButton) {
        guard let parameter = TuneParameter(rawValue: sender.tag) else { return }
        selectedParameter = parameter
        showParameter(parameter)
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func showParameter(_ parameter: TuneParameter) {
        parameterHost.subviews.forEach { $0.removeFromSuperview() }
        let row: UIView
        switch parameter {
        case .original:
            row = originalLayerRow()
        case .color:
            row = colorSelectionRow()
        case .cell:
            row = sliderRow(title: "Cell", slider: cellSlider, valueLabel: cellValueLabel)
        case .contrast:
            row = sliderRow(title: "Contrast", slider: contrastSlider, valueLabel: contrastValueLabel)
        case .brightness:
            row = sliderRow(title: "Bright", slider: brightnessSlider, valueLabel: brightnessValueLabel)
        case .dither:
            row = sliderRow(title: "Dither", slider: ditherSlider, valueLabel: ditherValueLabel)
        case .saturation:
            row = sliderRow(title: "Saturate", slider: saturationSlider, valueLabel: saturationValueLabel)
        }
        row.translatesAutoresizingMaskIntoConstraints = false
        parameterHost.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: parameterHost.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: parameterHost.trailingAnchor),
            row.topAnchor.constraint(equalTo: parameterHost.topAnchor),
            row.bottomAnchor.constraint(equalTo: parameterHost.bottomAnchor)
        ])

        parameterStack.arrangedSubviews.forEach { view in
            guard let button = view as? UIButton else { return }
            let isSelected = button.tag == parameter.rawValue
            button.tintColor = isSelected ? theme.colors.titleText : theme.colors.ink
            button.backgroundColor = isSelected ? theme.colors.title : theme.colors.panel
            button.viewWithTag(900)?.isHidden = !isSelected
        }
    }

    private func colorSelectionRow() -> UIView {
        let container = UIView()
        container.backgroundColor = theme.colors.window
        container.layer.borderWidth = 1.5
        container.layer.borderColor = theme.colors.ink.cgColor
        container.layer.cornerRadius = theme == .retroOS ? 4 : 0
        container.layer.cornerCurve = .continuous

        colorSwitch.accessibilityLabel = "Source Color"
        let colors = UIStackView()
        colors.axis = .horizontal
        colors.spacing = 0
        colors.alignment = .center

        recommendedColors.forEach { color in
            colors.addArrangedSubview(colorButton(color: color))
        }

        let pickerButton = UIButton(type: .system)
        pickerButton.setImage(UIImage(systemName: "paintpalette.fill"), for: .normal)
        pickerButton.tintColor = monochromeColor
        pickerButton.accessibilityLabel = "Choose custom color"
        pickerButton.widthAnchor.constraint(equalToConstant: 44).isActive = true
        pickerButton.heightAnchor.constraint(equalToConstant: 44).isActive = true
        pickerButton.addTarget(self, action: #selector(showColorPicker), for: .touchUpInside)
        colors.addArrangedSubview(pickerButton)

        colorSwitch.translatesAutoresizingMaskIntoConstraints = false
        colors.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(colorSwitch)
        container.addSubview(colors)
        colors.alpha = colorSwitch.isOn ? 0.3 : 1
        colors.isUserInteractionEnabled = !colorSwitch.isOn

        NSLayoutConstraint.activate([
            colorSwitch.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            colorSwitch.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            colors.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -4),
            colors.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            colors.leadingAnchor.constraint(greaterThanOrEqualTo: colorSwitch.trailingAnchor, constant: 4)
        ])
        return container
    }

    private func originalLayerRow() -> UIView {
        originalLayerSwitch.onTintColor = theme.colors.accent
        originalLayerSwitch.tintColor = theme.colors.ink
        originalLayerSwitch.layer.borderWidth = 1
        originalLayerSwitch.layer.borderColor = theme.colors.ink.cgColor
        originalLayerSwitch.layer.cornerRadius = 16

        originalOpacityValueLabel.textColor = theme.colors.ink
        originalOpacityValueLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        originalOpacityValueLabel.textAlignment = .right
        originalOpacityValueLabel.widthAnchor.constraint(equalToConstant: 32).isActive = true
        updateValueLabels()
        originalOpacitySlider.isEnabled = originalLayerSwitch.isOn
        originalOpacitySlider.alpha = originalLayerSwitch.isOn ? 1 : 0.35
        originalOpacityValueLabel.alpha = originalLayerSwitch.isOn ? 1 : 0.35

        let controls = UIStackView(arrangedSubviews: [originalLayerSwitch, originalOpacitySlider, originalOpacityValueLabel])
        controls.axis = .horizontal
        controls.spacing = 7
        controls.alignment = .center
        originalOpacitySlider.widthAnchor.constraint(equalToConstant: 94).isActive = true
        return settingRow(title: "Original", control: controls)
    }

    private func colorButton(color: UIColor) -> UIButton {
        let button = UIButton(type: .custom)
        button.accessibilityLabel = "Recommended color"
        button.widthAnchor.constraint(equalToConstant: 44).isActive = true
        button.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let swatch = UIView()
        swatch.backgroundColor = color
        swatch.layer.cornerRadius = 12
        swatch.layer.borderWidth = colorsMatch(color, monochromeColor) ? 3 : 1
        swatch.layer.borderColor = (colorsMatch(color, monochromeColor) ? UIColor.white : UIColor(white: 1, alpha: 0.24)).cgColor
        swatch.translatesAutoresizingMaskIntoConstraints = false
        swatch.isUserInteractionEnabled = false
        button.addSubview(swatch)
        NSLayoutConstraint.activate([
            swatch.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            swatch.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            swatch.widthAnchor.constraint(equalToConstant: 24),
            swatch.heightAnchor.constraint(equalToConstant: 24)
        ])
        button.addAction(UIAction { [weak self] _ in self?.selectMonochromeColor(color) }, for: .touchUpInside)
        return button
    }

    private func selectMonochromeColor(_ color: UIColor) {
        monochromeColor = color
        delegate?.styleSheet(self, didChangeMonochromeColor: color)
        showParameter(.color)
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func colorsMatch(_ lhs: UIColor, _ rhs: UIColor) -> Bool {
        let a = lhs.rgba
        let b = rhs.rgba
        return abs(a.red - b.red) < 0.01 && abs(a.green - b.green) < 0.01 && abs(a.blue - b.blue) < 0.01
    }

    @objc private func showColorPicker() {
        let picker = UIColorPickerViewController()
        picker.selectedColor = monochromeColor
        picker.supportsAlpha = false
        picker.delegate = self
        present(picker, animated: true)
    }

    func colorPickerViewControllerDidSelectColor(_ viewController: UIColorPickerViewController) {
        monochromeColor = viewController.selectedColor
        delegate?.styleSheet(self, didChangeMonochromeColor: monochromeColor)
    }

    func colorPickerViewControllerDidFinish(_ viewController: UIColorPickerViewController) {
        showParameter(.color)
    }

    private func configureSlider(_ slider: UISlider, minimum: Float, maximum: Float, action: Selector) {
        slider.minimumValue = minimum
        slider.maximumValue = maximum
        slider.minimumTrackTintColor = theme.colors.accent
        slider.maximumTrackTintColor = theme.colors.panel
        slider.setThumbImage(sliderThumbImage(), for: .normal)
        slider.setThumbImage(sliderThumbImage(highlighted: true), for: .highlighted)
        slider.addTarget(self, action: action, for: .valueChanged)
    }

    private func sliderThumbImage(highlighted: Bool = false) -> UIImage {
        let size = theme == .inkScreen ? CGSize(width: 22, height: 22) : CGSize(width: 18, height: 24)
        return UIGraphicsImageRenderer(size: size).image { _ in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)
            (highlighted ? theme.colors.accent : theme.colors.window).setFill()
            UIBezierPath(rect: rect).fill()
            theme.colors.ink.setStroke()
            let border = UIBezierPath(rect: rect)
            border.lineWidth = 2
            border.stroke()
            if theme == .win9x || theme == .w1n {
                theme.colors.ink.withAlphaComponent(0.45).setStroke()
                let line = UIBezierPath()
                line.move(to: CGPoint(x: rect.midX - 3, y: rect.minY + 4))
                line.addLine(to: CGPoint(x: rect.midX - 3, y: rect.maxY - 4))
                line.move(to: CGPoint(x: rect.midX + 3, y: rect.minY + 4))
                line.addLine(to: CGPoint(x: rect.midX + 3, y: rect.maxY - 4))
                line.stroke()
            }
        }
    }

    private func sliderRow(title: String, slider: UISlider, valueLabel: UILabel) -> UIView {
        valueLabel.textColor = theme.colors.ink
        valueLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        valueLabel.textAlignment = .right
        valueLabel.widthAnchor.constraint(equalToConstant: 38).isActive = true
        let controls = UIStackView(arrangedSubviews: [slider, valueLabel])
        controls.axis = .horizontal
        controls.spacing = 10
        return settingRow(title: title, control: controls)
    }

    private func styleButton(for style: ASCIIStyle) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(style.title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        button.titleLabel?.numberOfLines = 2
        button.titleLabel?.textAlignment = .center
        button.tintColor = style == selectedStyle ? .black : .white
        button.backgroundColor = style == selectedStyle ? UIColor(red: 1, green: 0.82, blue: 0.25, alpha: 1) : UIColor(white: 1, alpha: 0.1)
        button.layer.cornerRadius = 16
        button.layer.cornerCurve = .continuous
        button.heightAnchor.constraint(equalToConstant: 64).isActive = true
        button.addAction(UIAction { [weak self] _ in
            self?.select(style: style)
        }, for: .touchUpInside)
        return button
    }

    private func settingRow(title: String, control: UIView) -> UIView {
        let container = UIView()
        container.backgroundColor = theme.colors.window
        container.layer.borderWidth = 1.5
        container.layer.borderColor = theme.colors.ink.cgColor
        container.layer.cornerRadius = theme == .retroOS ? 4 : 0
        container.layer.cornerCurve = .continuous
        container.translatesAutoresizingMaskIntoConstraints = false
        container.heightAnchor.constraint(equalToConstant: 54).isActive = true

        let label = UILabel()
        label.text = title
        label.textColor = theme.colors.ink
        label.font = .systemFont(ofSize: 15, weight: .semibold)
        label.translatesAutoresizingMaskIntoConstraints = false

        control.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)
        container.addSubview(control)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            control.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            control.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            control.leadingAnchor.constraint(greaterThanOrEqualTo: label.trailingAnchor, constant: 20),
            control.widthAnchor.constraint(greaterThanOrEqualToConstant: 96)
        ])

        return container
    }

    private func select(style: ASCIIStyle) {
        selectedStyle = style
        delegate?.styleSheet(self, didSelect: style)
        view.subviews.forEach { $0.removeFromSuperview() }
        buildSheet()
    }

    @objc private func colorChanged() {
        delegate?.styleSheet(self, didChangeColorEnabled: colorSwitch.isOn)
        showParameter(.color)
    }

    @objc private func cellChanged() {
        cellSlider.value = round(cellSlider.value)
        updateValueLabels()
        delegate?.styleSheet(self, didChangeCellSize: cellSlider.value)
    }

    @objc private func contrastChanged() {
        contrastSlider.value = round(contrastSlider.value)
        updateValueLabels()
        delegate?.styleSheet(self, didChangeContrast: contrastSlider.value)
    }

    @objc private func brightnessChanged() {
        brightnessSlider.value = round(brightnessSlider.value)
        updateValueLabels()
        delegate?.styleSheet(self, didChangeBrightness: brightnessSlider.value)
    }

    @objc private func ditherChanged() {
        ditherSlider.value = round(ditherSlider.value)
        updateValueLabels()
        delegate?.styleSheet(self, didChangeDither: ditherSlider.value)
    }

    @objc private func saturationChanged() {
        saturationSlider.value = round(saturationSlider.value)
        updateValueLabels()
        delegate?.styleSheet(self, didChangeSaturation: saturationSlider.value)
    }

    @objc private func originalLayerChanged() {
        originalOpacitySlider.isEnabled = originalLayerSwitch.isOn
        originalOpacitySlider.alpha = originalLayerSwitch.isOn ? 1 : 0.35
        originalOpacityValueLabel.alpha = originalLayerSwitch.isOn ? 1 : 0.35
        delegate?.styleSheet(self, didChangeOriginalLayerEnabled: originalLayerSwitch.isOn)
    }

    @objc private func originalOpacityChanged() {
        originalOpacitySlider.value = round(originalOpacitySlider.value)
        updateValueLabels()
        delegate?.styleSheet(self, didChangeOriginalLayerOpacity: originalOpacitySlider.value)
    }

    @objc private func resetTuning() {
        colorSwitch.setOn(true, animated: true)
        cellSlider.value = 12
        contrastSlider.value = 118
        brightnessSlider.value = 0
        ditherSlider.value = 64
        saturationSlider.value = 118
        originalLayerSwitch.setOn(true, animated: true)
        originalOpacitySlider.value = 30
        monochromeColor = recommendedColors[0]
        updateValueLabels()
        delegate?.styleSheetDidResetTuning(self)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func updateValueLabels() {
        cellValueLabel.text = String(Int(cellSlider.value.rounded()))
        contrastValueLabel.text = String(Int(contrastSlider.value.rounded()))
        brightnessValueLabel.text = String(Int(brightnessSlider.value.rounded()))
        ditherValueLabel.text = String(Int(ditherSlider.value.rounded()))
        saturationValueLabel.text = String(Int(saturationSlider.value.rounded()))
        originalOpacityValueLabel.text = "\(Int(originalOpacitySlider.value.rounded()))%"
    }

    @objc private func close() {
        dismiss(animated: true)
    }
}

final class ClassicDesktopBackgroundView: UIView {
    var theme: AppTheme = .inkScreen { didSet { setNeedsDisplay() } }
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .white
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        theme.colors.desktop.setFill()
        context.fill(bounds)
        let dotColor: UIColor = theme == .win9x || theme == .w1n ? UIColor.white : UIColor.black
        dotColor.withAlphaComponent(theme == .inkScreen ? 0.32 : 0.22).setFill()
        for y in stride(from: CGFloat(0), to: bounds.height, by: 6) {
            let offset: CGFloat = Int(y / 6).isMultiple(of: 2) ? 0 : 3
            for x in stride(from: offset, to: bounds.width, by: 6) {
                context.fill(CGRect(x: x, y: y, width: 1.5, height: 1.5))
            }
        }
    }
}

final class ClassicWindowTitleBarView: UIView {
    private let titleLabel = UILabel()
    var theme: AppTheme = .inkScreen {
        didSet {
            backgroundColor = theme.colors.title
            titleLabel.backgroundColor = theme.colors.title
            titleLabel.textColor = theme.colors.titleText
            setNeedsDisplay()
        }
    }

    init(title: String) {
        super.init(frame: .zero)
        backgroundColor = theme.colors.title
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = title
        titleLabel.textColor = theme.colors.titleText
        titleLabel.backgroundColor = theme.colors.title
        titleLabel.font = .monospacedSystemFont(ofSize: 11, weight: .black)
        titleLabel.textAlignment = .center
        addSubview(titleLabel)
        NSLayoutConstraint.activate([
            titleLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, multiplier: 0.55)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        theme.colors.ink.setFill()
        context.fill(CGRect(x: 0, y: bounds.maxY - 2, width: bounds.width, height: 2))
        if theme == .inkScreen {
            let gap = max(60, titleLabel.intrinsicContentSize.width / 2 + 12)
            for y in stride(from: CGFloat(6), through: bounds.height - 7, by: 4) {
                context.fill(CGRect(x: 8, y: y, width: max(0, bounds.midX - gap - 8), height: 1))
                context.fill(CGRect(x: bounds.midX + gap, y: y, width: max(0, bounds.width - bounds.midX - gap - 8), height: 1))
            }
            theme.colors.window.setFill()
            context.fill(CGRect(x: 7, y: 5, width: 18, height: 18))
            theme.colors.ink.setStroke()
            context.setLineWidth(2)
            context.stroke(CGRect(x: 7, y: 5, width: 18, height: 18))
        } else {
            let buttonCount = theme == .w1n ? 1 : 3
            for index in 0..<buttonCount {
                let x = bounds.maxX - 24 - CGFloat(index) * 22
                theme.colors.window.setFill()
                context.fill(CGRect(x: x, y: 5, width: 18, height: 18))
                theme.colors.ink.setStroke()
                context.stroke(CGRect(x: x, y: 5, width: 18, height: 18))
            }
        }
    }
}

final class RetroViewfinderChromeView: UIView {
    struct Palette {
        let outer: UIColor
        let shell: UIColor
        let panel: UIColor
        let accent: UIColor
        let secondary: UIColor
        let model: String
        let indicator: UIColor
        let screenInsets: UIEdgeInsets
    }

    var frameStyle: ViewfinderFrameStyle = .amber {
        didSet { setNeedsDisplay() }
    }
    var appTheme: AppTheme = .inkScreen {
        didSet { setNeedsDisplay() }
    }

    static func palette(for style: ViewfinderFrameStyle) -> Palette {
        switch style {
        case .amber:
            return Palette(
                outer: UIColor(red: 0.035, green: 0.025, blue: 0.018, alpha: 1),
                shell: UIColor(red: 0.09, green: 0.055, blue: 0.028, alpha: 1),
                panel: UIColor(red: 0.12, green: 0.07, blue: 0.035, alpha: 1),
                accent: UIColor(red: 1, green: 0.72, blue: 0.28, alpha: 1),
                secondary: UIColor(red: 0.84, green: 0.54, blue: 0.19, alpha: 1),
                model: "AMBER-VISION 12",
                indicator: UIColor(red: 1, green: 0.32, blue: 0.12, alpha: 1),
                screenInsets: UIEdgeInsets(top: 52, left: 22, bottom: 54, right: 62)
            )
        case .broadcast:
            return Palette(
                outer: .white,
                shell: UIColor(white: 0.94, alpha: 1),
                panel: UIColor(red: 0.84, green: 0.83, blue: 0.76, alpha: 1),
                accent: .black,
                secondary: UIColor(white: 0.28, alpha: 1),
                model: "Macintosh 4.2",
                indicator: UIColor(red: 0.23, green: 0.72, blue: 0.27, alpha: 1),
                screenInsets: UIEdgeInsets(top: 40, left: 16, bottom: 68, right: 16)
            )
        case .portable:
            return Palette(
                outer: UIColor(red: 0.07, green: 0.025, blue: 0.028, alpha: 1),
                shell: UIColor(red: 0.16, green: 0.045, blue: 0.05, alpha: 1),
                panel: UIColor(red: 0.25, green: 0.075, blue: 0.07, alpha: 1),
                accent: UIColor(red: 0.94, green: 0.82, blue: 0.58, alpha: 1),
                secondary: UIColor(red: 0.62, green: 0.34, blue: 0.24, alpha: 1),
                model: "POCKET ASCII DMG-8",
                indicator: UIColor(red: 0.95, green: 0.72, blue: 0.18, alpha: 1),
                screenInsets: UIEdgeInsets(top: 58, left: 32, bottom: 104, right: 32)
            )
        case .terminal:
            return Palette(
                outer: UIColor(red: 0.018, green: 0.026, blue: 0.025, alpha: 1),
                shell: UIColor(red: 0.035, green: 0.075, blue: 0.07, alpha: 1),
                panel: UIColor(red: 0.045, green: 0.115, blue: 0.1, alpha: 1),
                accent: UIColor(red: 0.3, green: 0.92, blue: 0.7, alpha: 1),
                secondary: UIColor(red: 0.12, green: 0.46, blue: 0.36, alpha: 1),
                model: "DATA TERMINAL VT-80",
                indicator: UIColor(red: 0.3, green: 1, blue: 0.65, alpha: 1),
                screenInsets: UIEdgeInsets(top: 52, left: 30, bottom: 80, right: 30)
            )
        }
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let palette = Self.palette(for: frameStyle)
        let inner = bounds.inset(by: palette.screenInsets)

        if frameStyle == .broadcast {
            drawMacintoshWindow(context: context, screen: inner, palette: palette)
            return
        }

        palette.outer.setFill()
        UIRectFill(bounds)

        palette.panel.setFill()
        UIBezierPath(roundedRect: bounds.insetBy(dx: 8, dy: 8), cornerRadius: 18).fill()

        UIColor.black.setFill()
        UIBezierPath(roundedRect: inner, cornerRadius: 12).fill()

        palette.accent.withAlphaComponent(0.78).setStroke()
        let outerPath = UIBezierPath(roundedRect: bounds.insetBy(dx: 6, dy: 6), cornerRadius: 19)
        outerPath.lineWidth = 1.4
        outerPath.stroke()

        palette.secondary.withAlphaComponent(0.7).setStroke()
        let innerPath = UIBezierPath(roundedRect: inner.insetBy(dx: -2, dy: -2), cornerRadius: 14)
        innerPath.lineWidth = 1.2
        innerPath.stroke()

        drawCorners(in: inner.insetBy(dx: 10, dy: 10), color: palette.accent.withAlphaComponent(0.8))
        drawScrews(in: bounds, color: palette.secondary.withAlphaComponent(0.72))
        drawHardware(for: frameStyle, screen: inner, palette: palette)
        drawNameplate(palette, in: bounds)

        context.saveGState()
        UIColor(white: 1, alpha: 0.08).setStroke()
        context.setLineWidth(0.7)
        for index in 1...2 {
            let x = inner.minX + inner.width * CGFloat(index) / 3
            context.move(to: CGPoint(x: x, y: inner.minY))
            context.addLine(to: CGPoint(x: x, y: inner.maxY))
            let y = inner.minY + inner.height * CGFloat(index) / 3
            context.move(to: CGPoint(x: inner.minX, y: y))
            context.addLine(to: CGPoint(x: inner.maxX, y: y))
        }
        context.strokePath()
        context.restoreGState()
    }

    private func drawMacintoshWindow(context: CGContext, screen: CGRect, palette: Palette) {
        let colors = appTheme.colors
        colors.window.setFill()
        context.fill(bounds)

        colors.ink.setStroke()
        let outline = UIBezierPath(rect: bounds.insetBy(dx: 1, dy: 1))
        outline.lineWidth = 2
        outline.stroke()

        let titleBottom: CGFloat = 34
        context.setLineWidth(2)
        context.move(to: CGPoint(x: 0, y: titleBottom))
        context.addLine(to: CGPoint(x: bounds.maxX, y: titleBottom))
        context.strokePath()

        if appTheme == .inkScreen {
            colors.ink.setFill()
            for y in stride(from: CGFloat(7), through: CGFloat(27), by: 4) {
                context.fill(CGRect(x: 9, y: y, width: max(0, bounds.midX - 88), height: 1))
                context.fill(CGRect(x: bounds.midX + 88, y: y, width: max(0, bounds.width / 2 - 98), height: 1))
            }
            colors.window.setFill()
            context.fill(CGRect(x: 8, y: 7, width: 21, height: 21))
            colors.ink.setStroke()
            context.stroke(CGRect(x: 8, y: 7, width: 21, height: 21))
        } else {
            colors.title.setFill()
            context.fill(CGRect(x: 2, y: 2, width: bounds.width - 4, height: titleBottom - 4))
            let buttonCount = appTheme == .w1n ? 1 : 3
            for index in 0..<buttonCount {
                let x = bounds.maxX - 29 - CGFloat(index) * 25
                colors.window.setFill()
                context.fill(CGRect(x: x, y: 7, width: 20, height: 20))
                colors.ink.setStroke()
                context.stroke(CGRect(x: x, y: 7, width: 20, height: 20))
            }
        }

        UIColor.black.setFill()
        context.fill(screen)
        UIColor.black.setStroke()
        let screenBorder = UIBezierPath(rect: screen.insetBy(dx: -2, dy: -2))
        screenBorder.lineWidth = 2
        screenBorder.stroke()

        colors.panel.setFill()
        let lowerPanel = CGRect(x: 2, y: screen.maxY + 2, width: bounds.width - 4, height: bounds.maxY - screen.maxY - 4)
        context.fill(lowerPanel)
        colors.ink.setStroke()
        context.move(to: CGPoint(x: 2, y: lowerPanel.minY))
        context.addLine(to: CGPoint(x: bounds.maxX - 2, y: lowerPanel.minY))
        context.strokePath()

        colors.ink.setFill()
        for index in 0..<10 {
            context.fill(CGRect(x: 14 + CGFloat(index) * 7, y: lowerPanel.minY + 13, width: 3, height: 17))
        }
        let plate = CGRect(x: bounds.midX - 55, y: lowerPanel.minY + 16, width: 110, height: 22)
        colors.window.setFill()
        context.fill(plate)
        colors.ink.setStroke()
        let platePath = UIBezierPath(rect: plate)
        platePath.lineWidth = 1
        platePath.stroke()
        colors.accent.setFill()
        context.fill(CGRect(x: bounds.maxX - 28, y: lowerPanel.minY + 19, width: 7, height: 7))
        UIColor.black.setStroke()
        context.stroke(CGRect(x: bounds.maxX - 31, y: lowerPanel.minY + 34, width: 13, height: 8))
    }

    private func drawHardware(for style: ViewfinderFrameStyle, screen: CGRect, palette: Palette) {
        switch style {
        case .amber:
            drawTubeTVControls(screen: screen, palette: palette)
        case .broadcast:
            drawMacControls(screen: screen, palette: palette)
        case .portable:
            drawHandheldControls(screen: screen, palette: palette)
        case .terminal:
            drawTerminalControls(screen: screen, palette: palette)
        }
    }

    private func drawTubeTVControls(screen: CGRect, palette: Palette) {
        let panel = CGRect(x: screen.maxX + 8, y: screen.minY + 8, width: 42, height: screen.height - 16)
        palette.outer.withAlphaComponent(0.82).setFill()
        UIBezierPath(roundedRect: panel, cornerRadius: 5).fill()

        for index in 0..<2 {
            let center = CGPoint(x: panel.midX, y: panel.minY + 34 + CGFloat(index) * 54)
            palette.secondary.setFill()
            UIBezierPath(ovalIn: CGRect(x: center.x - 12, y: center.y - 12, width: 24, height: 24)).fill()
            palette.accent.setStroke()
            let knob = UIBezierPath(ovalIn: CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16))
            knob.lineWidth = 2
            knob.stroke()
            let tick = UIBezierPath()
            tick.move(to: center)
            tick.addLine(to: CGPoint(x: center.x + 5, y: center.y - 5))
            tick.stroke()
        }

        palette.secondary.withAlphaComponent(0.8).setFill()
        for index in 0..<7 {
            let y = panel.maxY - 74 + CGFloat(index) * 8
            UIRectFill(CGRect(x: panel.minX + 8, y: y, width: 26, height: 3))
        }
    }

    private func drawMacControls(screen: CGRect, palette: Palette) {
        let y = screen.maxY + 18
        palette.outer.withAlphaComponent(0.72).setFill()
        UIBezierPath(roundedRect: CGRect(x: screen.minX + 34, y: y, width: screen.width - 68, height: 9), cornerRadius: 2).fill()
        palette.secondary.setFill()
        UIRectFill(CGRect(x: screen.maxX - 70, y: y + 2, width: 42, height: 4))
        for index in 0..<8 {
            UIRectFill(CGRect(x: screen.minX + CGFloat(index) * 10, y: y + 25, width: 6, height: 13))
        }
        palette.indicator.setFill()
        UIBezierPath(ovalIn: CGRect(x: screen.maxX - 8, y: y + 26, width: 6, height: 6)).fill()
    }

    private func drawHandheldControls(screen: CGRect, palette: Palette) {
        let centerY = screen.maxY + 42
        palette.outer.setFill()
        UIRectFill(CGRect(x: screen.minX + 12, y: centerY - 5, width: 34, height: 10))
        UIRectFill(CGRect(x: screen.minX + 24, y: centerY - 17, width: 10, height: 34))
        palette.accent.withAlphaComponent(0.65).setStroke()
        let dpad = UIBezierPath(rect: CGRect(x: screen.minX + 12, y: centerY - 17, width: 34, height: 34))
        dpad.lineWidth = 1
        dpad.stroke()

        let buttonY = centerY - 7
        UIColor(red: 0.86, green: 0.13, blue: 0.24, alpha: 1).setFill()
        UIBezierPath(ovalIn: CGRect(x: screen.maxX - 74, y: buttonY, width: 22, height: 22)).fill()
        UIColor(red: 0.96, green: 0.7, blue: 0.16, alpha: 1).setFill()
        UIBezierPath(ovalIn: CGRect(x: screen.maxX - 42, y: buttonY - 10, width: 22, height: 22)).fill()
        palette.secondary.setFill()
        for index in 0..<5 {
            UIRectFill(CGRect(x: screen.midX - 24 + CGFloat(index) * 12, y: centerY + 28, width: 7, height: 18))
        }
    }

    private func drawTerminalControls(screen: CGRect, palette: Palette) {
        let keyboard = CGRect(x: screen.minX, y: screen.maxY + 18, width: screen.width, height: 38)
        palette.outer.withAlphaComponent(0.82).setFill()
        UIBezierPath(roundedRect: keyboard, cornerRadius: 4).fill()
        palette.secondary.withAlphaComponent(0.9).setFill()
        let columns = 12
        for row in 0..<3 {
            for column in 0..<columns {
                UIRectFill(CGRect(
                    x: keyboard.minX + 5 + CGFloat(column) * ((keyboard.width - 10) / CGFloat(columns)),
                    y: keyboard.minY + 5 + CGFloat(row) * 10,
                    width: 7,
                    height: 6
                ))
            }
        }
        palette.indicator.setFill()
        UIRectFill(CGRect(x: keyboard.maxX - 18, y: keyboard.maxY + 7, width: 10, height: 4))
    }

    private func drawNameplate(_ palette: Palette, in rect: CGRect) {
        let plate = CGRect(x: rect.maxX - 174, y: rect.maxY - 34, width: 140, height: 18)
        palette.outer.withAlphaComponent(0.88).setFill()
        UIBezierPath(roundedRect: plate, cornerRadius: 3).fill()
        palette.secondary.withAlphaComponent(0.7).setStroke()
        let border = UIBezierPath(roundedRect: plate, cornerRadius: 3)
        border.lineWidth = 0.8
        border.stroke()
        (palette.model as NSString).draw(
            in: plate.insetBy(dx: 6, dy: 3),
            withAttributes: [
                .font: UIFont.monospacedSystemFont(ofSize: 7, weight: .semibold),
                .foregroundColor: palette.accent.withAlphaComponent(0.9)
            ]
        )
        palette.indicator.setFill()
        UIBezierPath(ovalIn: CGRect(x: plate.minX - 13, y: plate.midY - 3, width: 6, height: 6)).fill()
    }

    private func drawCorners(in rect: CGRect, color: UIColor) {
        color.setStroke()
        let length: CGFloat = 44
        let path = UIBezierPath()
        path.lineWidth = 2.2
        path.lineCapStyle = .round

        path.move(to: CGPoint(x: rect.minX, y: rect.minY + length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.minY))

        path.move(to: CGPoint(x: rect.maxX - length, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + length))

        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.maxY))

        path.move(to: CGPoint(x: rect.maxX - length, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
        path.stroke()
    }

    private func drawFilmPerfs(in rect: CGRect, color: UIColor) {
        color.setFill()
        let perfSize = CGSize(width: 8, height: 18)
        for y in stride(from: rect.minY + 24, to: rect.maxY - 24, by: 44) {
            UIBezierPath(roundedRect: CGRect(x: rect.minX - 18, y: y, width: perfSize.width, height: perfSize.height), cornerRadius: 3).fill()
            UIBezierPath(roundedRect: CGRect(x: rect.maxX + 10, y: y, width: perfSize.width, height: perfSize.height), cornerRadius: 3).fill()
        }
    }

    private func drawScrews(in rect: CGRect, color: UIColor) {
        color.setFill()
        let points = [
            CGPoint(x: rect.minX + 20, y: rect.minY + 20),
            CGPoint(x: rect.maxX - 20, y: rect.minY + 20),
            CGPoint(x: rect.minX + 20, y: rect.maxY - 20),
            CGPoint(x: rect.maxX - 20, y: rect.maxY - 20)
        ]
        points.forEach { point in
            UIBezierPath(ovalIn: CGRect(x: point.x - 3, y: point.y - 3, width: 6, height: 6)).fill()
        }
    }
}

final class FilteredVideoRecorder {
    private let writer: AVAssetWriter
    private let input: AVAssetWriterInput
    private let adaptor: AVAssetWriterInputPixelBufferAdaptor
    private let queue = DispatchQueue(label: "ascii.cam.video.writer.queue")
    private let outputURL: URL
    private let size: CGSize
    private var frameIndex: Int64 = 0
    private var didStart = false
    private var isFinishing = false

    init(outputURL: URL, size: CGSize) throws {
        self.outputURL = outputURL
        self.size = CGSize(width: Int(size.width), height: Int(size.height))
        try? FileManager.default.removeItem(at: outputURL)

        writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(size.width),
            AVVideoHeightKey: Int(size.height)
        ])
        input.expectsMediaDataInRealTime = true
        adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: Int(size.width),
                kCVPixelBufferHeightKey as String: Int(size.height)
            ]
        )

        guard writer.canAdd(input) else {
            throw NSError(domain: "ASCII CAM", code: 1, userInfo: [NSLocalizedDescriptionKey: "Cannot start video writer"])
        }
        writer.add(input)
    }

    func append(image: UIImage) {
        queue.async { [weak self] in
            guard let self, !self.isFinishing else { return }
            if !self.didStart {
                self.writer.startWriting()
                self.writer.startSession(atSourceTime: .zero)
                self.didStart = true
            }
            guard self.input.isReadyForMoreMediaData, let pixelBuffer = self.makePixelBuffer(from: image) else { return }
            let time = CMTime(value: self.frameIndex, timescale: 6)
            self.adaptor.append(pixelBuffer, withPresentationTime: time)
            self.frameIndex += 1
        }
    }

    func finish(completion: @escaping (Result<URL, Error>) -> Void) {
        queue.async { [self] in
            self.isFinishing = true
            guard self.didStart else {
                completion(.failure(NSError(domain: "ASCII CAM", code: 2, userInfo: [NSLocalizedDescriptionKey: "No video frames recorded"])))
                return
            }
            self.input.markAsFinished()
            self.writer.finishWriting {
                if let error = self.writer.error {
                    completion(.failure(error))
                } else {
                    completion(.success(self.outputURL))
                }
            }
        }
    }

    private func makePixelBuffer(from image: UIImage) -> CVPixelBuffer? {
        guard let pool = adaptor.pixelBufferPool else { return nil }
        var pixelBuffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixelBuffer)
        guard let pixelBuffer else { return nil }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard
            let context = CGContext(
                data: CVPixelBufferGetBaseAddress(pixelBuffer),
                width: Int(size.width),
                height: Int(size.height),
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            ),
            let cgImage = image.cgImage
        else {
            return nil
        }

        context.draw(cgImage, in: CGRect(origin: .zero, size: size))
        return pixelBuffer
    }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
