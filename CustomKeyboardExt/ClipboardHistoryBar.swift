import UIKit

protocol ClipboardHistoryBarDelegate: AnyObject {
    func clipboardBarDidSelect(_ text: String)
    func clipboardBarDidRequestClear()
}

final class ClipboardHistoryBar: UIView {
    weak var delegate: ClipboardHistoryBarDelegate?
    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let clearButton = UIButton(type: .system)
    private var theme: KeyboardTheme = .defaultDark

    /// পুরো টেক্সট এখানে থাকে; বাটনে শুধু ছাঁটা প্রিভিউ দেখায়
    private var items: [String] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)

        stack.axis = .horizontal
        stack.spacing = 8
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        clearButton.setTitle("🗑️", for: .normal)
        clearButton.addTarget(self, action: #selector(clearTapped), for: .touchUpInside)
        clearButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(clearButton)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            scrollView.trailingAnchor.constraint(equalTo: clearButton.leadingAnchor, constant: -8),
            scrollView.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),

            stack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scrollView.heightAnchor),

            clearButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            clearButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            clearButton.widthAnchor.constraint(equalToConstant: 32)
        ])
    }

    func reload(with newItems: [String]) {
        items = newItems
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        if items.isEmpty {
            let label = UILabel()
            label.text = "ক্লিপবোর্ড খালি"
            label.font = .systemFont(ofSize: 14)
            label.textColor = theme.toolbarText
            stack.addArrangedSubview(label)
            return
        }

        for (index, item) in items.enumerated() {
            let button = UIButton(type: .system)
            let singleLine = item.replacingOccurrences(of: "\n", with: " ")
            let preview = singleLine.count > 20 ? String(singleLine.prefix(20)) + "…" : singleLine
            button.setTitle(preview, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 14)
            button.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
            button.backgroundColor = theme.keyBackground
            button.setTitleColor(theme.keyText, for: .normal)
            button.layer.cornerRadius = 6
            button.tag = index
            button.addTarget(self, action: #selector(itemTapped(_:)), for: .touchUpInside)
            stack.addArrangedSubview(button)
        }
    }

    func applyTheme(_ theme: KeyboardTheme) {
        self.theme = theme
        backgroundColor = theme.toolbarBackground
        clearButton.tintColor = theme.toolbarText
    }

    @objc private func itemTapped(_ sender: UIButton) {
        guard sender.tag >= 0, sender.tag < items.count else { return }
        delegate?.clipboardBarDidSelect(items[sender.tag])
    }

    @objc private func clearTapped() {
        delegate?.clipboardBarDidRequestClear()
    }
}
