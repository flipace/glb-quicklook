import GLTFKit2
import QuickLookUI
import SceneKit

@objc(GLBPreviewProvider)
final class PreviewController: NSViewController, QLPreviewingController {
    private let viewport = Viewport(frame: NSRect(x: 0, y: 0, width: 800, height: 680),
                                    options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
    private let clips = NSPopUpButton()
    private let play = NSButton()

    override func loadView() {
        preferredContentSize = viewport.frame.size
        viewport.backgroundColor = NSColor(white: 0.145, alpha: 1)
        viewport.antialiasingMode = .multisampling2X
        viewport.preferredFramesPerSecond = 60
        viewport.rendersContinuously = false
        view = viewport
    }

    func preparePreviewOfFile(at url: URL) async throws {
        _ = view
        do {
            let model = try await Task.detached(priority: .userInitiated) {
                try autoreleasepool { try Model(url: url) }
            }.value
            viewport.orbit = model.camera
            viewport.scene = model.scene
            viewport.pointOfView = model.camera.node
            if !model.animations.isEmpty { addPlaybackControls(model.animations) }
        } catch {
            let message = NSTextField(wrappingLabelWithString: error.localizedDescription)
            message.textColor = .white
            message.alignment = .center
            message.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(message)
            NSLayoutConstraint.activate([
                message.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                message.centerYAnchor.constraint(equalTo: view.centerYAnchor),
                message.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, multiplier: 0.8)
            ])
        }
    }

    private func addPlaybackControls(_ animations: [GLTFSCNAnimation]) {
        for (index, animation) in animations.enumerated() {
            let title = animation.name.isEmpty ? "Animation \(index + 1)" : animation.name
            let item = clips.menu?.addItem(withTitle: title, action: nil, keyEquivalent: "")
            item?.representedObject = animation.animationPlayer
        }
        clips.setAccessibilityLabel("Animation clip")
        clips.selectItem(at: 0)
        clips.target = self
        clips.action = #selector(selectClip)
        clips.widthAnchor.constraint(lessThanOrEqualToConstant: 260).isActive = true
        play.bezelStyle = .rounded
        play.target = self
        play.action = #selector(togglePlayback)
        setPlaying(false)
        let bar = NSStackView(views: [play, clips])
        bar.appearance = NSAppearance(named: .darkAqua)
        bar.translatesAutoresizingMaskIntoConstraints = false
        viewport.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.bottomAnchor.constraint(equalTo: viewport.bottomAnchor, constant: -16),
            bar.centerXAnchor.constraint(equalTo: viewport.centerXAnchor)
        ])
    }

    @objc private func selectClip() {
        guard let player = clips.selectedItem?.representedObject as? SCNAnimationPlayer else { return }
        player.animation.repeatCount = .infinity
        player.animation.usesSceneTimeBase = true
        viewport.sceneTime = 0
        viewport.scene?.rootNode.addAnimationPlayer(player, forKey: "clip")
        player.play()
        setPlaying(true)
    }

    @objc private func togglePlayback() {
        if viewport.scene?.rootNode.animationPlayer(forKey: "clip") == nil {
            selectClip()
        } else {
            setPlaying(!viewport.isPlaying)
        }
    }

    private func setPlaying(_ playing: Bool) {
        viewport.isPlaying = playing
        play.toolTip = playing ? "Pause" : "Play"
        play.image = NSImage(systemSymbolName: playing ? "pause.fill" : "play.fill",
                             accessibilityDescription: play.toolTip)
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        setPlaying(false)
    }
}

private final class Viewport: SCNView {
    var orbit: OrbitCamera?

    override func layout() {
        super.layout()
        orbit?.resize(aspect: bounds.width / max(1, bounds.height))
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { orbit?.reset() }
    }

    override func mouseDragged(with event: NSEvent) {
        orbit?.orbit(dx: event.deltaX, dy: event.deltaY)
    }

    override func scrollWheel(with event: NSEvent) {
        orbit?.zoom(-event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 0.006 : 0.09))
    }

    override func magnify(with event: NSEvent) {
        orbit?.zoom(-event.magnification)
    }
}
