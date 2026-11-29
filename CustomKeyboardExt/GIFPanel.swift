import UIKit

protocol GIFPanelDelegate: AnyObject {
    func gifPanelDidSelect(data: Data, url: String)
    func gifPanelDidRequestSwitchToABC()
    func gifPanelRequestQueryText() -> String
    func gifPanelDidReport(_ message: String)
}

/// GIPHY-ভিত্তিক GIF প্যানেল (Google Tenor API ৩০ জুন ২০২৬-এ বন্ধ হয়ে গেছে)।
/// কিবোর্ডের ভেতরে সার্চ-বারে টাইপ করা যায় না (কিবোর্ড নিজেই এখানে ইনপুট), তাই ক্যাটাগরি-চিপ আর "লেখা দিয়ে খুঁজুন" বাটন দেওয়া হয়েছে।
final class GIFPanel: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    weak var delegate: GIFPanelDelegate?

    private struct GIFItem {
        let previewURL: String
        let sendURL: String
    }

    private var items: [GIFItem] = []
    private var theme: KeyboardTheme = .defaultDark
    private let chipScroll = UIScrollView()
    private let chipStack = UIStackView()
    private let statusLabel = UILabel()
    private let abcButton = UIButton(type: .system)
    private var collectionView: UICollectionView!
    private var hasLoadedOnce = false
    private var loadedWithKey = ""
    private var requestToken = 0

    private let chips: [(title: String, query: String)] = [
        ("🔍 লেখা দিয়ে", ""),
        ("🔥 Trending", ""),
        ("😂 Funny", "funny"),
        ("❤️ Love", "love"),
        ("😢 Sad", "sad"),
        ("🙏 Thanks", "thank you"),
        ("😮 Wow", "wow"),
        ("👍 OK", "ok"),
        ("🎉 Party", "celebrate")
    ]

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: - Setup

    private func setup() {
        clipsToBounds = true

        chipScroll.showsHorizontalScrollIndicator = false
        chipScroll.translatesAutoresizingMaskIntoConstraints = false
        addSubview(chipScroll)

        chipStack.axis = .horizontal
        chipStack.spacing = 6
        chipStack.translatesAutoresizingMaskIntoConstraints = false
        chipScroll.addSubview(chipStack)

        for (index, chip) in chips.enumerated() {
            let button = UIButton(type: .system)
            button.setTitle(chip.title, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
            button.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
            button.layer.cornerRadius = 12
            button.tag = index
            button.addTarget(self, action: #selector(chipTapped(_:)), for: .touchUpInside)
            chipStack.addArrangedSubview(button)
        }

        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 4
        layout.minimumLineSpacing = 4
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(GIFCell.self, forCellWithReuseIdentifier: "GIFCell")
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        addSubview(collectionView)

        statusLabel.numberOfLines = 0
        statusLabel.textAlignment = .center
        statusLabel.font = .systemFont(ofSize: 13)
        statusLabel.isHidden = true
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(statusLabel)

        abcButton.setTitle("ABC", for: .normal)
        abcButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        abcButton.addTarget(self, action: #selector(abcTapped), for: .touchUpInside)
        abcButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(abcButton)

        NSLayoutConstraint.activate([
            chipScroll.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            chipScroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            chipScroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            chipScroll.heightAnchor.constraint(equalToConstant: 30),

            chipStack.leadingAnchor.constraint(equalTo: chipScroll.leadingAnchor),
            chipStack.trailingAnchor.constraint(equalTo: chipScroll.trailingAnchor),
            chipStack.topAnchor.constraint(equalTo: chipScroll.topAnchor),
            chipStack.bottomAnchor.constraint(equalTo: chipScroll.bottomAnchor),
            chipStack.heightAnchor.constraint(equalTo: chipScroll.heightAnchor),

            collectionView.topAnchor.constraint(equalTo: chipScroll.bottomAnchor, constant: 6),
            collectionView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            collectionView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            collectionView.bottomAnchor.constraint(equalTo: abcButton.topAnchor, constant: -4),

            statusLabel.centerXAnchor.constraint(equalTo: collectionView.centerXAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: collectionView.centerYAnchor),
            statusLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -16),

            abcButton.leadingAnchor.constraint(equalTo: leadingAnchor),
            abcButton.trailingAnchor.constraint(equalTo: trailingAnchor),
            abcButton.bottomAnchor.constraint(equalTo: bottomAnchor),
            abcButton.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    // MARK: - Public

    /// প্যানেল সামনে আসার সময় ডেলিগেট কল করে: প্রথমবার (বা key বদলালে) Trending লোড করে
    func panelWillShow() {
        let key = KeyboardSettings.giphyAPIKey
        if !hasLoadedOnce || key != loadedWithKey {
            hasLoadedOnce = true
            loadedWithKey = key
            load(query: "")
        }
    }

    func applyTheme(_ theme: KeyboardTheme) {
        self.theme = theme
        backgroundColor = theme.background
        statusLabel.textColor = theme.toolbarText
        abcButton.setTitleColor(theme.accentColor, for: .normal)
        for case let button as UIButton in chipStack.arrangedSubviews {
            button.setTitleColor(theme.keyText, for: .normal)
            button.backgroundColor = theme.keyBackground
        }
        collectionView.reloadData()
    }

    // MARK: - Actions

    @objc private func abcTapped() {
        HapticManager.shared.keyTap()
        delegate?.gifPanelDidRequestSwitchToABC()
    }

    @objc private func chipTapped(_ sender: UIButton) {
        HapticManager.shared.selectionTap()
        if sender.tag == 0 {
            let text = (delegate?.gifPanelRequestQueryText() ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty {
                delegate?.gifPanelDidReport("আগে টেক্সট বক্সে কিছু লিখুন, তারপর এই বাটন চাপুন")
            } else {
                load(query: text)
            }
        } else {
            load(query: chips[sender.tag].query)
        }
    }

    // MARK: - Networking (GIPHY)

    private func showStatus(_ message: String?) {
        if let message = message {
            statusLabel.text = message
            statusLabel.isHidden = false
        } else {
            statusLabel.isHidden = true
        }
    }

    private func load(query: String) {
        let key = KeyboardSettings.giphyAPIKey
        guard !key.isEmpty else {
            items = []
            collectionView.reloadData()
            showStatus("GIPHY API Key নেই\nSweetkey অ্যাপ > Settings > AI ও GIF কী থেকে দিন")
            return
        }

        let endpoint = query.isEmpty ? "trending" : "search"
        var components = URLComponents(string: "https://api.giphy.com/v1/gifs/\(endpoint)")
        var queryItems = [
            URLQueryItem(name: "api_key", value: key),
            URLQueryItem(name: "limit", value: "24"),
            URLQueryItem(name: "rating", value: "pg-13")
        ]
        if !query.isEmpty {
            queryItems.append(URLQueryItem(name: "q", value: query))
        }
        components?.queryItems = queryItems
        guard let url = components?.url else {
            showStatus("URL তৈরি করা যায়নি")
            return
        }

        requestToken += 1
        let token = requestToken
        showStatus("লোড হচ্ছে…")

        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self, token == self.requestToken else { return }
                if let error = error {
                    self.showStatus("নেটওয়ার্ক ব্যর্থ: \(error.localizedDescription)\nAllow Full Access চালু আছে তো?")
                    return
                }
                if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    self.showStatus("GIPHY এরর (\(http.statusCode)) — API Key ঠিক আছে তো?")
                    return
                }
                guard let data = data else {
                    self.showStatus("কোনো ডেটা আসেনি")
                    return
                }
                let parsed = GIFPanel.parse(data)
                self.items = parsed
                self.collectionView.reloadData()
                self.collectionView.setContentOffset(.zero, animated: false)
                self.showStatus(parsed.isEmpty ? "কোনো GIF পাওয়া যায়নি" : nil)
            }
        }.resume()
    }

    private static func parse(_ data: Data) -> [GIFItem] {
        guard let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let list = json["data"] as? [[String: Any]] else { return [] }

        var result: [GIFItem] = []
        for entry in list {
            guard let images = entry["images"] as? [String: Any] else { continue }
            func url(_ name: String) -> String? {
                guard let object = images[name] as? [String: Any] else { return nil }
                return object["url"] as? String
            }
            guard let preview = url("fixed_width_small") ?? url("fixed_width") else { continue }
            guard let send = url("downsized") ?? url("original") ?? url("fixed_width") else { continue }
            result.append(GIFItem(previewURL: preview, sendURL: send))
        }
        return result
    }

    // MARK: - Collection View

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "GIFCell", for: indexPath) as! GIFCell
        cell.configure(urlString: items[indexPath.item].previewURL)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = max(60, floor((collectionView.bounds.width - 8) / 3))
        return CGSize(width: width, height: width)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let item = items[indexPath.item]
        HapticManager.shared.success()
        guard let url = URL(string: item.sendURL) else { return }
        delegate?.gifPanelDidReport("GIF ডাউনলোড হচ্ছে…")

        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let data = data, !data.isEmpty {
                    self.delegate?.gifPanelDidSelect(data: data, url: item.sendURL)
                } else {
                    self.delegate?.gifPanelDidReport("GIF ডাউনলোড ব্যর্থ হয়েছে")
                }
            }
        }.resume()
    }
}

final class GIFCell: UICollectionViewCell {
    private let imageView = UIImageView()
    private var currentURL: String?
    private static let cache = NSCache<NSString, UIImage>()

    override init(frame: CGRect) {
        super.init(frame: frame)
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 8
        imageView.backgroundColor = UIColor.systemGray5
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

    override func prepareForReuse() {
        super.prepareForReuse()
        currentURL = nil
        imageView.image = nil
    }

    func configure(urlString: String) {
        currentURL = urlString
        imageView.image = nil

        if let cached = GIFCell.cache.object(forKey: urlString as NSString) {
            imageView.image = cached
            return
        }
        guard let url = URL(string: urlString) else { return }

        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data, let image = UIImage(data: data) else { return }
            GIFCell.cache.setObject(image, forKey: urlString as NSString)
            DispatchQueue.main.async {
                guard let self = self, self.currentURL == urlString else { return }
                self.imageView.image = image
            }
        }.resume()
    }
}
