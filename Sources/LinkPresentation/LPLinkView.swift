// `LPLinkView`: the rich link card. No metadata is fetched for it here, so it shows what it was
// given: the metadata's title (or the URL's host) over the host, on a rounded grouped card.
import UIKit

open class LPLinkView: UIView {
    /// The link the card describes; setting it shows the new title and host.
    open var metadata: LPLinkMetadata { didSet { update() } }

    private let titleLabel = UILabel()
    private let hostLabel = UILabel()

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
        titleLabel.font = .preferredFont(forTextStyle: .subheadline)
        titleLabel.numberOfLines = 2
        hostLabel.font = .preferredFont(forTextStyle: .footnote)
        hostLabel.textColor = .secondaryLabel
        addSubview(titleLabel)
        addSubview(hostLabel)
        update()
    }

    private var host: String? { (metadata.url ?? metadata.originalURL)?.host }

    private func update() {
        titleLabel.text = metadata.title ?? host
        hostLabel.text = host
        setNeedsLayout()
    }

    open override var intrinsicContentSize: CGSize { CGSize(width: UIView.noIntrinsicMetric, height: 64) }

    open override func sizeThatFits(_ size: CGSize) -> CGSize { CGSize(width: size.width, height: 64) }

    open override func layoutSubviews() {
        super.layoutSubviews()
        let inset: CGFloat = 12
        let width = max(0, bounds.width - inset * 2)
        let title = titleLabel.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        let hostSize = hostLabel.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        let top = max(inset, (bounds.height - title.height - 2 - hostSize.height) / 2)
        titleLabel.frame = CGRect(x: inset, y: top, width: width, height: title.height)
        hostLabel.frame = CGRect(x: inset, y: titleLabel.frame.maxY + 2, width: width, height: hostSize.height)
    }
}
