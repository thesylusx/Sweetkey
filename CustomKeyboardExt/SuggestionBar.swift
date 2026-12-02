import UIKit

protocol SuggestionBarDelegate: AnyObject {
    func suggestionBarDidSelect(_ suggestion: String)
}

final class SuggestionBar: UIView {
    weak var delegate: SuggestionBarDelegate?

    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)
    private var theme: KeyboardTheme = .defaultDark
    private var suggestions: [String] = []

    // Glass effect (glassmorphism)
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
    private let separator = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        // সবার নিচে ব্লার লেয়ার
        isOpaque = false
        backgroundColor = .clear
        blurView.translatesAutoresizingMaskIntoConstraints = false
        blurView.isUserInteractionEnabled = false
        addSubview(blurView)
        NSLayoutConstraint.activate([
            blurView.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: trailingAnchor),
            blurView.topAnchor.constraint(equalTo: topAnchor),
            blurView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        scrollView.showsHorizontalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)

        stack.axis = .horizontal
        stack.spacing = 8
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(loadingIndicator)

        separator.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        separator.isUserInteractionEnabled = false
        separator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(separator)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            stack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scrollView.heightAnchor),

            loadingIndicator.centerXAnchor.constraint(equalTo: centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: centerYAnchor),

            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: bottomAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5)
        ])
    }

    // MARK: - Public

    func update(suggestions: [String]) {
        self.suggestions = suggestions
        rebuild()
    }

    func clear() {
        suggestions = []
        rebuild()
    }

    func showLoading() {
        clear()
        loadingIndicator.startAnimating()
        isUserInteractionEnabled = false
    }

    func hideLoading() {
        loadingIndicator.stopAnimating()
        isUserInteractionEnabled = true
    }

    func applyTheme(_ theme: KeyboardTheme) {
        self.theme = theme
        // সলিড ব্যাকগ্রাউন্ড নয় — থিমের রং হালকা tint হয়ে ব্লারের ওপর বসে
        backgroundColor = .clear
        blurView.contentView.backgroundColor = theme.toolbarBackground.withAlphaComponent(0.35)
        loadingIndicator.color = theme.toolbarText
        rebuild()
    }

    // MARK: - Private

    private func rebuild() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (index, suggestion) in suggestions.enumerated() {
            let button = UIButton(type: .system)
            button.setTitle(suggestion, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 16, weight: index == 0 ? .semibold : .regular)
            button.setTitleColor(index == 0 ? theme.accentColor : theme.keyText, for: .normal)
            button.contentEdgeInsets = UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12)
            // আধা-স্বচ্ছ চিপ, যাতে ব্লার ব্যাকগ্রাউন্ড চিপের নিচ দিয়ে হালকা দেখা যায়
            button.backgroundColor = theme.keyBackground.withAlphaComponent(0.55)
            button.layer.cornerRadius = 8
            button.tag = index
            button.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)
            stack.addArrangedSubview(button)
        }
    }

    @objc private func tapped(_ sender: UIButton) {
        guard sender.tag >= 0, sender.tag < suggestions.count else { return }
        delegate?.suggestionBarDidSelect(suggestions[sender.tag])
    }
}
