import UIKit

protocol GIFPanelDelegate: AnyObject {
    func gifPanelDidSelect(url: String)
    func gifPanelDidRequestSwitchToABC()
}

class GIFPanel: UIView, UICollectionViewDataSource, UICollectionViewDelegate, UISearchBarDelegate {
    weak var delegate: GIFPanelDelegate?
    
    // ⚠️ এখানে Tenor API Key বসান (https://developers.google.com/tenor/guides/quickstart)
    private let tenorAPIKey = "YOUR_TENOR_API_KEY_HERE"
    
    private var gifs: [String] = [] // URL Strings
    private let searchBar = UISearchBar()
    private var collectionView: UICollectionView!
    private var theme: KeyboardTheme = .defaultDark

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        // সার্চ বার
        searchBar.placeholder = "Search Tenor GIFs..."
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        addSubview(searchBar)

        // কালেকশন ভিউ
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

        // নিচের সারি (ABC ফিরে যাওয়ার জন্য)
        let abcBtn = UIButton(type: .system)
        abcBtn.setTitle("ABC", for: .normal)
        abcBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        abcBtn.addTarget(self, action: #selector(abcTapped), for: .touchUpInside)
        abcBtn.translatesAutoresizingMaskIntoConstraints = false
        addSubview(abcBtn)

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            searchBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            searchBar.heightAnchor.constraint(equalToConstant: 40),

            collectionView.topAnchor.constraint(equalTo: searchBar.bottomAnchor),
            collectionView.leadingAnchor.constraint(equalTo: leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: abcBtn.topAnchor, constant: -4),

            abcBtn.leadingAnchor.constraint(equalTo: leadingAnchor),
            abcBtn.trailingAnchor.constraint(equalTo: trailingAnchor),
            abcBtn.bottomAnchor.constraint(equalTo: bottomAnchor),
            abcBtn.heightAnchor.constraint(equalToConstant: 36)
        ])

        // ডেমো ডেটা (API না থাকলে যাতে খালি না দেখায়)
        self.gifs = [
            "https://media.tenor.com/2Yz9F0bV3mAAAAAM/happy-dance.gif",
            "https://media.tenor.com/x8v1oNUOmg4AAAAj/hello-hi.gif"
        ]
    }

    func applyTheme(_ theme: KeyboardTheme) {
        self.theme = theme
        backgroundColor = theme.background
        searchBar.barTintColor = theme.toolbarBackground
        searchBar.tintColor = theme.accentColor
        collectionView.reloadData()
    }

    @objc private func abcTapped() {
        HapticManager.shared.keyTap()
        delegate?.gifPanelDidRequestSwitchToABC()
    }

    // MARK: - Search Bar
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        guard let query = searchBar.text, !query.isEmpty, tenorAPIKey != "YOUR_TENOR_API_KEY_HERE" else { return }
        fetchGIFs(query: query)
    }

    private func fetchGIFs(query: String) {
        // Tenor API কল লজিক
        let urlString = "https://tenor.googleapis.com/v2/search?q=\(query)&key=\(tenorAPIKey)&limit=20"
        guard let url = URL(string: urlString) else { return }
        
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data else { return }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let results = json["results"] as? [[String: Any]] {
                let urls = results.compactMap { $0["media_formats"] as? [String: Any] }
                                  .compactMap { $0["gif"] as? [String: Any] }
                                  .compactMap { $0["url"] as? String }
                DispatchQueue.main.async {
                    self?.gifs = urls
                    self?.collectionView.reloadData()
                }
            }
        }.resume()
    }

    // MARK: - Collection View
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return gifs.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "GIFCell", for: indexPath) as! GIFCell
        cell.configure(urlString: gifs[indexPath.item])
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = (collectionView.bounds.width - 12) / 3
        return CGSize(width: width, height: width)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        HapticManager.shared.success()
        delegate?.gifPanelDidSelect(url: gifs[indexPath.item])
    }
}

class GIFCell: UICollectionViewCell {
    private let imageView = UIImageView()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 8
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
    
    func configure(urlString: String) {
        // আসল অ্যাপে এখানে SDWebImage বা Kingfisher লাইব্রেরি দিয়ে ইমেজ লোড করতে হবে।
        // আপাতত একটি প্লেসহোল্ডার কালার দেখাচ্ছি
        imageView.backgroundColor = .systemGray4
    }
}