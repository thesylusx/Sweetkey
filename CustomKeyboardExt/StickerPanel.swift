import UIKit

protocol StickerPanelDelegate: AnyObject {
    func stickerPanelDidSelect(image: UIImage)
    func stickerPanelDidRequestSwitchToABC()
}

class StickerPanel: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    weak var delegate: StickerPanelDelegate?

    private var stickers: [UIImage] = []
    private var collectionView: UICollectionView!
    private let emptyLabel = UILabel()
    private var theme: KeyboardTheme = .defaultDark

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        clipsToBounds = true

        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 6
        layout.minimumLineSpacing = 6
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(StickerCell.self, forCellWithReuseIdentifier: "StickerCell")
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        addSubview(collectionView)

        emptyLabel.text = "কোনো স্টিকার নেই\nSweetkey অ্যাপের Sticker Maker থেকে বানান"
        emptyLabel.numberOfLines = 0
        emptyLabel.textAlignment = .center
        emptyLabel.font = .systemFont(ofSize: 13)
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(emptyLabel)

        let abcBtn = UIButton(type: .system)
        abcBtn.setTitle("ABC", for: .normal)
        abcBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        abcBtn.addTarget(self, action: #selector(abcTapped), for: .touchUpInside)
        abcBtn.translatesAutoresizingMaskIntoConstraints = false
        addSubview(abcBtn)

        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            collectionView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            collectionView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            collectionView.bottomAnchor.constraint(equalTo: abcBtn.topAnchor, constant: -4),

            emptyLabel.centerXAnchor.constraint(equalTo: collectionView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: collectionView.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
            emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -16),

            abcBtn.leadingAnchor.constraint(equalTo: leadingAnchor),
            abcBtn.trailingAnchor.constraint(equalTo: trailingAnchor),
            abcBtn.bottomAnchor.constraint(equalTo: bottomAnchor),
            abcBtn.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    func reloadStickers() {
        stickers.removeAll()
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: KeyboardSettings.suiteName) {
            let keys: [URLResourceKey] = [.contentModificationDateKey]
            if let files = try? FileManager.default.contentsOfDirectory(at: containerURL, includingPropertiesForKeys: keys) {
                let pngs = files.filter { $0.pathExtension.lowercased() == "png" }
                let sorted = pngs.sorted { first, second in
                    let firstDate = (try? first.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date.distantPast
                    let secondDate = (try? second.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date.distantPast
                    return firstDate > secondDate
                }
                for file in sorted {
                    if let data = try? Data(contentsOf: file), let img = UIImage(data: data) {
                        stickers.append(img)
                    }
                }
            }
        }
        emptyLabel.isHidden = !stickers.isEmpty
        collectionView.reloadData()
    }

    func applyTheme(_ theme: KeyboardTheme) {
        self.theme = theme
        backgroundColor = theme.background
        emptyLabel.textColor = theme.toolbarText
        subviews.compactMap { $0 as? UIButton }.forEach { $0.setTitleColor(theme.accentColor, for: .normal) }
        collectionView.reloadData()
    }

    @objc private func abcTapped() {
        HapticManager.shared.keyTap()
        delegate?.stickerPanelDidRequestSwitchToABC()
    }

    // MARK: - DataSource / Delegate

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return stickers.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "StickerCell", for: indexPath) as! StickerCell
        cell.configure(image: stickers[indexPath.item])
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = max(40, floor((collectionView.bounds.width - 18) / 4))
        return CGSize(width: width, height: width)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        HapticManager.shared.success()
        delegate?.stickerPanelDidSelect(image: stickers[indexPath.item])
    }
}

class StickerCell: UICollectionViewCell {
    private let imageView = UIImageView()
    override init(frame: CGRect) {
        super.init(frame: frame)
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
    func configure(image: UIImage) { imageView.image = image }
}
