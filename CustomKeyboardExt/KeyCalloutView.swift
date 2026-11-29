import UIKit

/// কী চাপলে উপরে বড় হয়ে ভেসে ওঠা প্রিভিউ (callout) বাবল।
/// নিচের অংশ (stem) বাটনটির মাপের, উপরের অংশ (bubble) অপেক্ষাকৃত চওড়া।
final class KeyCalloutView: UIView {

    private let shapeLayer = CAShapeLayer()
    private let label = UILabel()
    private let bubbleHeight: CGFloat = 52
    private let sidePadding: CGFloat = 12
    private var stemLeft: CGFloat = 0
    private var stemWidth: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear

        shapeLayer.shadowColor = UIColor.black.cgColor
        shapeLayer.shadowOpacity = 0.35
        shapeLayer.shadowRadius = 4
        shapeLayer.shadowOffset = CGSize(width: 0, height: 1)
        layer.addSublayer(shapeLayer)

        label.textAlignment = .center
        label.font = .systemFont(ofSize: 34, weight: .regular)
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        addSubview(label)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(text: String, theme: KeyboardTheme) {
        label.text = text
        label.textColor = theme.keyText
        shapeLayer.fillColor = theme.keyBackground.cgColor
        shapeLayer.strokeColor = theme.specialKeyBackground.cgColor
        shapeLayer.lineWidth = 0.5
    }

    /// faceRect = container-এর কো-অর্ডিনেটে বাটনের দৃশ্যমান (rounded) অংশের ফ্রেম
    func present(above faceRect: CGRect, in container: UIView) {
        let width = faceRect.width + sidePadding * 2
        let height = bubbleHeight + faceRect.height
        var x = faceRect.minX - sidePadding
        x = max(2, min(x, container.bounds.width - width - 2))
        let y = max(0, faceRect.minY - bubbleHeight)

        stemLeft = faceRect.minX - x
        stemWidth = faceRect.width
        frame = CGRect(x: x, y: y, width: width, height: height)

        container.addSubview(self)
        setNeedsLayout()
        layoutIfNeeded()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shapeLayer.frame = bounds
        let path = makePath(in: bounds.size)
        shapeLayer.path = path.cgPath
        shapeLayer.shadowPath = path.cgPath
        CATransaction.commit()
        label.frame = CGRect(x: stemLeft - 8, y: 2, width: stemWidth + 16, height: bubbleHeight - 6)
    }

    private func makePath(in size: CGSize) -> UIBezierPath {
        let w = size.width
        let h = size.height
        let r: CGFloat = 10
        let r2: CGFloat = 6
        let neck: CGFloat = 8
        let sl = stemLeft
        let sr = stemLeft + stemWidth
        let by = bubbleHeight

        let p = UIBezierPath()
        p.move(to: CGPoint(x: r, y: 0))
        p.addLine(to: CGPoint(x: w - r, y: 0))
        p.addArc(withCenter: CGPoint(x: w - r, y: r), radius: r, startAngle: -CGFloat.pi / 2, endAngle: 0, clockwise: true)
        p.addLine(to: CGPoint(x: w, y: by - neck))
        p.addCurve(to: CGPoint(x: sr, y: by + neck),
                   controlPoint1: CGPoint(x: w, y: by),
                   controlPoint2: CGPoint(x: sr, y: by))
        p.addLine(to: CGPoint(x: sr, y: h - r2))
        p.addArc(withCenter: CGPoint(x: sr - r2, y: h - r2), radius: r2, startAngle: 0, endAngle: CGFloat.pi / 2, clockwise: true)
        p.addLine(to: CGPoint(x: sl + r2, y: h))
        p.addArc(withCenter: CGPoint(x: sl + r2, y: h - r2), radius: r2, startAngle: CGFloat.pi / 2, endAngle: CGFloat.pi, clockwise: true)
        p.addLine(to: CGPoint(x: sl, y: by + neck))
        p.addCurve(to: CGPoint(x: 0, y: by - neck),
                   controlPoint1: CGPoint(x: sl, y: by),
                   controlPoint2: CGPoint(x: 0, y: by))
        p.addLine(to: CGPoint(x: 0, y: r))
        p.addArc(withCenter: CGPoint(x: r, y: r), radius: r, startAngle: CGFloat.pi, endAngle: 3 * CGFloat.pi / 2, clockwise: true)
        p.close()
        return p
    }
}
