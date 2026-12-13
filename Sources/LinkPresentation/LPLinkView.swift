// `LPLinkView`: the rich link card. No metadata is fetched for it here, so it shows what it was
// given. With a title, the title over the host on a rounded grouped card; with only a URL, the
// iOS placeholder: one row of the host with the Safari compass at the end, on a filled pill
// (iOS 27: 58.67 tall, secondary fill, radius 10, 16 insets, 23.33 compass).
import UIKit

open class LPLinkView: UIView {
    /// The link the card describes; setting it shows the new title and host.
    open var metadata: LPLinkMetadata { didSet { update() } }

    private let titleLabel = UILabel()
    private let hostLabel = UILabel()
    private let compass = UIImageView()

    /// Whether the card shows the URL-only placeholder row (no title to show).
    private var isPlaceholder: Bool { metadata.title?.isEmpty ?? true }

    public init(metadata: LPLinkMetadata) {
        self.metadata = metadata
        super.init(frame: .zero)
        setUp()
    }

    public convenience init(url: URL) {
        let metadata = LPLinkMetadata()
        metadata.originalURL = url
        metadata.url = url
        self.init(metadata: metadata)
    }

    public override convenience init(frame: CGRect) {
        self.init(metadata: LPLinkMetadata())
        self.frame = frame
    }

    public required init?(coder: NSCoder) { return nil }

    private func setUp() {
        backgroundColor = .secondarySystemBackground
        layer.cornerRadius = 12
        clipsToBounds = true
        // The card keeps its height in SwiftUI rather than taking the proposed one.
        setContentHuggingPriority(.required, for: .vertical)
        setContentCompressionResistancePriority(.required, for: .vertical)
        titleLabel.font = .preferredFont(forTextStyle: .subheadline)
        titleLabel.numberOfLines = 2
        hostLabel.font = .preferredFont(forTextStyle: .footnote)
        hostLabel.textColor = .secondaryLabel
        compass.image = UIImage(systemName: "safari.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 19))
        compass.contentMode = .scaleAspectFit
        compass.tintColor = .secondaryLabel
        addSubview(titleLabel)
        addSubview(hostLabel)
        addSubview(compass)
        update()
    }

    private var host: String? { (metadata.url ?? metadata.originalURL)?.host }

    private func update() {
        titleLabel.text = metadata.title ?? host
        hostLabel.text = host
        titleLabel.isHidden = isPlaceholder
        compass.isHidden = !isPlaceholder
        backgroundColor = isPlaceholder ? .secondarySystemFill : .secondarySystemBackground
        layer.cornerRadius = isPlaceholder ? 10 : 12
        hostLabel.font = .preferredFont(forTextStyle: isPlaceholder ? .subheadline : .footnote)
        setNeedsLayout()
    }

    private var cardHeight: CGFloat { isPlaceholder ? 58 + 2.0 / 3 : 64 }

    open override var intrinsicContentSize: CGSize { CGSize(width: UIView.noIntrinsicMetric, height: cardHeight) }

    open override func sizeThatFits(_ size: CGSize) -> CGSize { CGSize(width: size.width, height: cardHeight) }

    open override func layoutSubviews() {
        super.layoutSubviews()
        if isPlaceholder {
            let inset: CGFloat = 16, side: CGFloat = 23 + 1.0 / 3
            compass.frame = CGRect(x: bounds.width - inset - side, y: (bounds.height - side) / 2, width: side, height: side)
            let width = max(0, compass.frame.minX - inset * 2)
            let hostSize = hostLabel.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
            hostLabel.frame = CGRect(x: inset, y: (bounds.height - hostSize.height) / 2, width: width, height: hostSize.height)
            return
        }
        let inset: CGFloat = 12
        let width = max(0, bounds.width - inset * 2)
        let title = titleLabel.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        let hostSize = hostLabel.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        let top = max(inset, (bounds.height - title.height - 2 - hostSize.height) / 2)
        titleLabel.frame = CGRect(x: inset, y: top, width: width, height: title.height)
        hostLabel.frame = CGRect(x: inset, y: titleLabel.frame.maxY + 2, width: width, height: hostSize.height)
    }
}
