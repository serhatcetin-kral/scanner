import UIKit
import CoreImage

/// Native iOS document editor. Returns a cropped UIImage through `onApply`.
final class DocumentCropViewController: UIViewController {
    var onApply: ((UIImage) -> Void)?
    var onCancel: (() -> Void)?

    private let originalImage: UIImage
    private let imageView = UIImageView()
    private let cropView = CropSelectionView()
    private let angleLabel = UILabel()
    private let angleSlider = UISlider()

    private let rotationRuler = UIView()
    private let rotationIndicator = UIView()
    private let zoomSlider = UISlider()
    private let editorArea = UIView()
    private let controls = UIStackView()
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])
    private var angle: CGFloat = 0
    private var quarterTurns = 0
    private var zoom: CGFloat = 1
    private var cropRect = CGRect.zero
    private var dragStartRect = CGRect.zero
    private var dragStartPoint = CGPoint.zero
    private var dragHandle: CropHandle = .move
    private var initialized = false
    private var isProcessing = false
    private let minimumCropSide: CGFloat = 60

    init(image: UIImage) {
        self.originalImage = image.normalizedOrientation()
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        title = "Crop Document"
        setupUI()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard editorArea.bounds.width > 0, editorArea.bounds.height > 0 else { return }
        if !initialized {
            initialized = true
            resetCropToImage()
        } else {
            cropRect = cropRect.intersection(editorArea.bounds)
            if cropRect.isNull || cropRect.width < minimumCropSide || cropRect.height < minimumCropSide {
                resetCropToImage()
            } else {
                cropView.frame = cropRect
            }
        }
        updateImageTransform()
        rotationRuler.layoutIfNeeded()


       updateRotationRuler()
    }

    private func setupUI() {
        editorArea.translatesAutoresizingMaskIntoConstraints = false
       editorArea.backgroundColor = UIColor(white: 0.88, alpha: 1.0)
        editorArea.clipsToBounds = true
        view.addSubview(editorArea)

        imageView.image = originalImage
        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = false
        editorArea.addSubview(imageView)

        cropView.backgroundColor = .clear
        cropView.isUserInteractionEnabled = true
        editorArea.addSubview(cropView)
        cropView.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(handleCropPan(_:))))

        controls.axis = .vertical
        controls.spacing = 10
        controls.alignment = .fill
        controls.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(controls)

        angleLabel.text = "Straighten: 0.0°"
        angleLabel.textColor = .white
        angleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        angleLabel.textAlignment = .center
        controls.addArrangedSubview(angleLabel)

        angleSlider.minimumValue = -180
        angleSlider.maximumValue = 180
        angleSlider.value = 0
        angleSlider.minimumTrackTintColor = .systemYellow
        angleSlider.maximumTrackTintColor = UIColor(white: 0.35, alpha: 1)
        angleSlider.thumbTintColor = .white
        angleSlider.addTarget(self, action: #selector(angleChanged), for: .valueChanged)

        controls.addArrangedSubview(angleSlider)
rotationRuler.translatesAutoresizingMaskIntoConstraints = false
rotationRuler.backgroundColor = .clear
rotationRuler.heightAnchor.constraint(equalToConstant: 28).isActive = true
controls.addArrangedSubview(rotationRuler)

let tickCount = 25

for index in 0..<tickCount {
    let tick = UIView()
    let isMajor = index % 4 == 0

    tick.backgroundColor = isMajor
        ? .white
        : UIColor(white: 0.55, alpha: 1)

    tick.translatesAutoresizingMaskIntoConstraints = false
    rotationRuler.addSubview(tick)

    NSLayoutConstraint.activate([
        tick.widthAnchor.constraint(equalToConstant: isMajor ? 2 : 1),
        tick.heightAnchor.constraint(equalToConstant: isMajor ? 16 : 9),
        tick.centerXAnchor.constraint(
            equalTo: rotationRuler.leadingAnchor,
            constant: 0
        ),
        tick.bottomAnchor.constraint(equalTo: rotationRuler.bottomAnchor)
    ])

    // Position each tick evenly after layout.
    tick.tag = 1000 + index
}

rotationIndicator.translatesAutoresizingMaskIntoConstraints = false
rotationIndicator.backgroundColor = .systemYellow
rotationIndicator.layer.cornerRadius = 1.5
rotationRuler.addSubview(rotationIndicator)

NSLayoutConstraint.activate([
    rotationIndicator.widthAnchor.constraint(equalToConstant: 3),
    rotationIndicator.heightAnchor.constraint(equalToConstant: 24),
    rotationIndicator.centerXAnchor.constraint(equalTo: rotationRuler.centerXAnchor),
    rotationIndicator.centerYAnchor.constraint(equalTo: rotationRuler.centerYAnchor)
])

let rotationButtons = UIStackView()
rotationButtons.axis = .horizontal
rotationButtons.distribution = .fillEqually
rotationButtons.spacing = 12

let rotateLeftButton = makeButton(
    "↶ Rotate Left 90°",
    action: #selector(rotateLeftTapped)
)

let rotateRightButton = makeButton(
    "↷ Rotate Right 90°",
    action: #selector(rotateRightTapped)
)

rotationButtons.addArrangedSubview(rotateLeftButton)
rotationButtons.addArrangedSubview(rotateRightButton)

controls.addArrangedSubview(rotationButtons)
        let zoomTitle = UILabel()
        zoomTitle.text = "Scale"
        zoomTitle.textColor = .white
        zoomTitle.textAlignment = .center
        zoomTitle.font = .systemFont(ofSize: 14)
        controls.addArrangedSubview(zoomTitle)

        zoomSlider.minimumValue = 1
        zoomSlider.maximumValue = 3
        zoomSlider.value = 1
        zoomSlider.addTarget(self, action: #selector(zoomChanged), for: .valueChanged)
        controls.addArrangedSubview(zoomSlider)

        let actions = UIStackView()
        actions.axis = .horizontal
        actions.distribution = .fillEqually
        actions.spacing = 12
        let cancelButton = makeButton("Cancel", action: #selector(cancelTapped))
        let resetButton = makeButton("Reset", action: #selector(resetTapped))
        let applyButton = makeButton("Apply", action: #selector(applyTapped))
        actions.addArrangedSubview(cancelButton)
        actions.addArrangedSubview(resetButton)
        actions.addArrangedSubview(applyButton)
        controls.addArrangedSubview(actions)

        NSLayoutConstraint.activate([
            editorArea.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            editorArea.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            editorArea.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            editorArea.bottomAnchor.constraint(equalTo: controls.topAnchor, constant: -8),
            controls.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            controls.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            controls.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12)
        ])
    }

    private func makeButton(_ title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = UIColor(white: 0.22, alpha: 1)
        button.layer.cornerRadius = 9
        button.heightAnchor.constraint(equalToConstant: 44).isActive = true
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    private func imageFitRect() -> CGRect {
        let bounds = editorArea.bounds
        guard originalImage.size.width > 0, originalImage.size.height > 0 else { return bounds }
        let factor = min(bounds.width / originalImage.size.width,
                         bounds.height / originalImage.size.height)
        let size = CGSize(width: originalImage.size.width * factor,
                          height: originalImage.size.height * factor)
        return CGRect(x: bounds.midX - size.width / 2,
                      y: bounds.midY - size.height / 2,
                      width: size.width, height: size.height)
    }

    private func resetCropToImage() {
        let fitted = imageFitRect()
        cropRect = fitted.insetBy(dx: fitted.width * 0.04, dy: fitted.height * 0.04)
        cropView.frame = cropRect
    }

    private func updateImageTransform() {
        let fit = imageFitRect()
        imageView.transform = .identity
        imageView.frame = fit
        imageView.transform = CGAffineTransform(rotationAngle: angle * .pi / 180)
            .scaledBy(x: zoom, y: zoom)
        editorArea.bringSubviewToFront(cropView)
    }

private func updateRotationRuler() {
    let rulerWidth = rotationRuler.bounds.width
    guard rulerWidth > 0 else { return }

    let tickCount = 25
    let tickSpacing = rulerWidth / CGFloat(tickCount - 1)

    // Move the ruler relative to the current rotation angle.
   let straightenAngle = CGFloat(angleSlider.value)
   let offset = straightenAngle * tickSpacing / 15

    for index in 0..<tickCount {
        guard let tick = rotationRuler.viewWithTag(1000 + index) else {
            continue
        }

        let position = tickSpacing * CGFloat(index) - offset

        for constraint in rotationRuler.constraints {
            if constraint.firstItem === tick,
               constraint.firstAttribute == .centerX {
                constraint.constant = position
                break
            }
        }
    }
}
@objc private func angleChanged() {
    let straightenAngle = CGFloat(angleSlider.value)

    // Combine 90-degree turns with fine straightening.
    angle = CGFloat(quarterTurns * 90) + straightenAngle

    angleLabel.text = String(
        format: "Straighten: %.1f°",
        Double(straightenAngle)
    )

    updateImageTransform()
    updateRotationRuler()
}

@objc private func rotateLeftTapped() {
    quarterTurns -= 1
    angleChanged()
}

@objc private func rotateRightTapped() {
    quarterTurns += 1
    angleChanged()
}
    @objc private func zoomChanged() {
        zoom = CGFloat(zoomSlider.value)
        updateImageTransform()
    }

   @objc private func resetTapped() {
       quarterTurns = 0
       angle = 0
       zoom = 1

       angleSlider.value = 0
       zoomSlider.value = 1
       angleLabel.text = "Straighten: 0.0°"

       resetCropToImage()
       updateImageTransform()
       updateRotationRuler()
   }

    @objc private func cancelTapped() {
        if let onCancel { onCancel() } else { dismiss(animated: true) }
    }

    @objc private func handleCropPan(_ gesture: UIPanGestureRecognizer) {
        let point = gesture.location(in: editorArea)
        switch gesture.state {
        case .began:
            dragStartRect = cropRect
            dragStartPoint = point
            dragHandle = cropView.handle(at: gesture.location(in: cropView))
        case .changed:
            let dx = point.x - dragStartPoint.x
            let dy = point.y - dragStartPoint.y
            var rect = dragStartRect
            switch dragHandle {
            case .move:
                rect.origin.x += dx
                rect.origin.y += dy
                rect.origin.x = max(0, min(rect.origin.x, editorArea.bounds.width - rect.width))
                rect.origin.y = max(0, min(rect.origin.y, editorArea.bounds.height - rect.height))
            case .topLeft:
                rect.origin.x += dx; rect.size.width -= dx
                rect.origin.y += dy; rect.size.height -= dy
            case .topRight:
                rect.size.width += dx
                rect.origin.y += dy; rect.size.height -= dy
            case .bottomLeft:
                rect.origin.x += dx; rect.size.width -= dx
                rect.size.height += dy
            case .bottomRight:
                rect.size.width += dx; rect.size.height += dy
            }
            if dragHandle != .move {
                let left = max(0, min(rect.minX, dragStartRect.maxX - minimumCropSide))
                let top = max(0, min(rect.minY, dragStartRect.maxY - minimumCropSide))
                let right = min(editorArea.bounds.maxX, max(rect.maxX, left + minimumCropSide))
                let bottom = min(editorArea.bounds.maxY, max(rect.maxY, top + minimumCropSide))
                rect = CGRect(x: left, y: top, width: right - left, height: bottom - top)
            }
            if rect.width >= minimumCropSide && rect.height >= minimumCropSide {
                cropRect = rect
                cropView.frame = rect
                cropView.setNeedsDisplay()
            }
        default:
            break
        }
    }

    @objc private func applyTapped() {
        guard !isProcessing, cropRect.width > 1, cropRect.height > 1 else { return }
        isProcessing = true
        let source = originalImage
        let angleSnapshot = angle
        let zoomSnapshot = zoom
        let fit = imageFitRect()
        let cropSnapshot = cropRect
        let areaCenter = CGPoint(x: editorArea.bounds.midX, y: editorArea.bounds.midY)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let scale = source.size.width / max(fit.width, 1)
            let outputWidth = Int((cropSnapshot.width * scale).rounded())
            let outputHeight = Int((cropSnapshot.height * scale).rounded())
            guard outputWidth > 0, outputHeight > 0,
                  outputWidth < 16000, outputHeight < 16000,
                  let cgImage = source.cgImage else {
                DispatchQueue.main.async { self.showError("Invalid crop size") }
                return
            }

            // Map each output pixel back to the original image, using the same
            // centered rotation and zoom as the live preview.
            let pixelScale = scale
            let theta = angleSnapshot * .pi / 180
            let cosine = cos(theta)
            let sine = sin(theta)
            let originalWidth = CGFloat(cgImage.width)
            let originalHeight = CGFloat(cgImage.height)
            let centerX = areaCenter.x
            let centerY = areaCenter.y
            let originX = cropSnapshot.minX
            let originY = cropSnapshot.minY
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: outputWidth, height: outputHeight), format: {
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                format.opaque = false
                return format
            }())
            let result = renderer.image { context in
                let cg = context.cgContext
                cg.interpolationQuality = .high
                cg.translateBy(x: -originX * pixelScale, y: -originY * pixelScale)
                cg.scaleBy(x: pixelScale, y: pixelScale)
                cg.translateBy(x: centerX, y: centerY)
                cg.rotate(by: theta)
                cg.scaleBy(x: zoomSnapshot, y: zoomSnapshot)
                cg.translateBy(x: -fit.width / 2, y: -fit.height / 2)
                // UIImage.draw uses UIKit's top-left image coordinate system.
                UIImage(cgImage: cgImage).draw(in: CGRect(x: 0, y: 0, width: fit.width, height: fit.height))
                _ = (cosine, sine, originalWidth, originalHeight)
            }
            DispatchQueue.main.async {
                self.isProcessing = false
                if let onApply = self.onApply {
                    onApply(result)
                } else {
                    self.dismiss(animated: true)
                }
            }
        }
    }

    private func showError(_ message: String) {
        isProcessing = false
        let alert = UIAlertController(title: "Crop failed", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

private enum CropHandle {
    case move, topLeft, topRight, bottomLeft, bottomRight
}

private final class CropSelectionView: UIView {
    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.setStrokeColor(UIColor.systemBlue.cgColor)
        ctx.setLineWidth(2)
        ctx.stroke(bounds.insetBy(dx: 1, dy: 1))
        ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.65).cgColor)
        ctx.setLineWidth(1)
        for i in 1...2 {
            let x = bounds.width * CGFloat(i) / 3
            let y = bounds.height * CGFloat(i) / 3
            ctx.move(to: CGPoint(x: x, y: 0))
            ctx.addLine(to: CGPoint(x: x, y: bounds.height))
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: bounds.width, y: y))
        }
        ctx.strokePath()
        for point in [CGPoint(x: 0, y: 0), CGPoint(x: bounds.maxX, y: 0),
                      CGPoint(x: 0, y: bounds.maxY), CGPoint(x: bounds.maxX, y: bounds.maxY)] {
            let square = CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10)
            ctx.setFillColor(UIColor.systemBlue.cgColor)
            ctx.fill(square)
        }
    }

    func handle(at point: CGPoint) -> CropHandle {
        let threshold: CGFloat = 35
        if point.x < threshold && point.y < threshold { return .topLeft }
        if point.x > bounds.width - threshold && point.y < threshold { return .topRight }
        if point.x < threshold && point.y > bounds.height - threshold { return .bottomLeft }
        if point.x > bounds.width - threshold && point.y > bounds.height - threshold { return .bottomRight }
        return .move
    }
}

private extension UIImage {
    func normalizedOrientation() -> UIImage {
        if imageOrientation == .up { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in draw(in: CGRect(origin: .zero, size: size)) }
    }
}
