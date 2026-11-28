import UIKit

class GIFPanel: UIView {
    // Tenor API ইন্টিগ্রেশনের জন্য এখানে কলেকশন ভিউ এবং API কল করতে হবে
    // আপাতত একটি প্লেসহোল্ডার
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .darkGray
        let label = UILabel()
        label.text = "Tenor GIFs Here"
        label.textColor = .white
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
}