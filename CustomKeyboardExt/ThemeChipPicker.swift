import UIKit

/// ⚙️ প্যানেলের থিম বাছাই: সব প্রিসেট থিম একটি আড়াআড়ি স্ক্রলযোগ্য চিপ-সারিতে।
/// তালিকা আসে `KeyboardTheme.all` থেকে — নতুন থিম যোগ করলে নিজে থেকেই চিপ হয়ে যাবে।
final class ThemeChipPicker: UIView {

    /// চিপে ট্যাপ করলে থিমের id দিয়ে ডাকা হয়
    var onSelect: ((String) -> Void)?

    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private var chips: [UIButton] = []
    private let themes = KeyboardTheme.all
    private var selectedID = ""
    private var panelTheme: KeyboardTheme = .defaultDark

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)

        stack.axis = .horizontal
        stack.spacing = 8
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        for index in themes.indices {
            let chip = UIButton(type: .system)
            chip.tag = index
            chip.layer.cornerRadius = 19
            chip.layer.masksToBounds = true
            chip.layer.borderWidth = 1
            chip.addTarget(self, action: #selector(chipTapped(_:)), for: .touchUpInside)
            stack.addArrangedSubview(chip)
            chips.append(chip)
        }

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 38),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),

            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stack.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor)
        ])

        refresh()
    }

    /// প্যানেলের বর্তমান থিমের রংয়ে চিপ সাজায়
    func applyTheme(_ theme: KeyboardTheme) {
        panelTheme = theme
        refresh()
    }

    /// সেভ করা থিম থেকে নির্বাচিত চিপ দেখায় ("custom" বা অজানা হলে কোনো চিপ নয়) ও সেটাকে দৃশ্যে আনে
    func select(id: String) {
        selectedID = id
        refresh()
        guard let index = themes.firstIndex(where: { $0.id == id }) else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self = self, index < self.chips.count else { return }
            self.scrollView.scrollRectToVisible(self.chips[index].frame.insetBy(dx: -24, dy: 0), animated: false)
        }
    }

    private func refresh() {
        let theme = panelTheme
        // নির্বাচিত চিপের লেখা: accent উজ্জ্বল হলে কালো, নইলে সাদা — যেন সবসময় পড়া যায়
        let selectedText: UIColor = theme.accentColor.luminance > 0.6 ? .black : .white

        for (index, chip) in chips.enumerated() {
            let selected = themes[index].id == selectedID

            var config = UIButton.Configuration.plain()
            config.title = themes[index].displayName
            config.contentInsets = NSDirectionalEdgeInsets(top: 7, leading: 14, bottom: 7, trailing: 14)
            config.baseForegroundColor = selected ? selectedText : theme.keyText
            config.background.backgroundColor = selected ? theme.accentColor : theme.keyBackground
            config.background.cornerRadius = 19
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var outgoing = incoming
                outgoing.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
                return outgoing
            }
            chip.configuration = config
            chip.layer.borderColor = (selected ? theme.accentColor : theme.accentColor.withAlphaComponent(0.35)).cgColor
        }
    }

    @objc private func chipTapped(_ sender: UIButton) {
        guard sender.tag >= 0, sender.tag < themes.count else { return }
        selectedID = themes[sender.tag].id
        refresh()
        onSelect?(selectedID)
    }
}
