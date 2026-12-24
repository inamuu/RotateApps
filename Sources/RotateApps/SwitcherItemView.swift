import AppKit

/// A stable colour per profile name, so the same Chrome profile always shows up in the same colour.
enum ProfilePalette {
    private static let colors: [NSColor] = [
        blue, orange, green, violet, red, teal, yellow
    ]

    private static let blue = NSColor(calibratedRed: 0.05, green: 0.45, blue: 1.00, alpha: 1)
    private static let orange = NSColor(calibratedRed: 1.00, green: 0.50, blue: 0.00, alpha: 1)
    private static let green = NSColor(calibratedRed: 0.05, green: 0.72, blue: 0.25, alpha: 1)
    private static let violet = NSColor(calibratedRed: 0.50, green: 0.25, blue: 1.00, alpha: 1)
    private static let red = NSColor(calibratedRed: 0.95, green: 0.15, blue: 0.15, alpha: 1)
    private static let teal = NSColor(calibratedRed: 0.00, green: 0.70, blue: 0.80, alpha: 1)
    private static let yellow = NSColor(calibratedRed: 1.00, green: 0.80, blue: 0.00, alpha: 1)

    /// Names that spell out a colour ("profile_green", "Work") get that colour; the rest are hashed.
    private static let keywordColors: [(String, NSColor)] = [
        ("work", blue), ("blue", blue), ("orange", orange), ("green", green), ("purple", violet),
        ("violet", violet), ("red", red), ("teal", teal), ("yellow", yellow)
    ]

    static func color(for name: String) -> NSColor {
        let lowered = name.lowercased()
        if let match = keywordColors.first(where: { lowered.contains($0.0) }) {
            return match.1
        }
        // FNV-1a keeps the mapping stable across launches, unlike `hashValue`.
        var hash: UInt32 = 2_166_136_261
        for byte in name.utf8 {
            hash ^= UInt32(byte)
            hash = hash &* 16_777_619
        }
        return colors[Int(hash % UInt32(colors.count))]
    }
}

final class SwitcherItemView: NSView {
    static func itemHeight(for size: CGFloat) -> CGFloat {
        thumbnailHeight(for: size) + 59
    }

    static func thumbnailHeight(for size: CGFloat) -> CGFloat {
        max(48, size * 0.52)
    }

    var isSelected: Bool = false {
        didSet { updateSelection() }
    }

    /// The window that had focus when the switcher opened.
    var isActiveWindow: Bool = false {
        didSet { activeBadge.isHidden = !isActiveWindow }
    }

    private(set) var windowInfo: WindowInfo

    private let imageView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let appLabel = NSTextField(labelWithString: "")
    private let profileBadge = ProfileBadgeView()
    private let profileStripe = NSView()
    private let activeBadge = ProfileBadgeView()
    private let headerRow = NSStackView()
    private let size: CGFloat
    private let showThumbnail: Bool
    private let theme: SwitcherTheme

    init(window: WindowInfo, size: CGFloat, showThumbnail: Bool, theme: SwitcherTheme) {
        self.windowInfo = window
        self.size = size
        self.showThumbnail = showThumbnail
        self.theme = theme
        super.init(frame: NSRect(x: 0, y: 0, width: size, height: Self.itemHeight(for: size)))
        setup()
        apply(window: window, isNewWindow: true)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: size, height: Self.itemHeight(for: size))
    }

    /// Refreshes labels and badge in place. This runs on every key press, so the thumbnail is only
    /// reloaded for a different window; `refreshThumbnail` covers the start of a session.
    func update(window: WindowInfo) {
        let isNewWindow = window.id != windowInfo.id
        windowInfo = window
        apply(window: window, isNewWindow: isNewWindow)
    }

    private func setup() {
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.masksToBounds = true

        profileStripe.wantsLayer = true
        profileStripe.translatesAutoresizingMaskIntoConstraints = false

        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.wantsLayer = true
        imageView.layer?.cornerRadius = 6
        imageView.layer?.masksToBounds = true
        imageView.layer?.backgroundColor = theme.thumbnailColor.cgColor

        appLabel.lineBreakMode = .byTruncatingTail
        appLabel.maximumNumberOfLines = 1
        appLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        profileBadge.setContentCompressionResistancePriority(.required, for: .horizontal)
        profileBadge.setContentHuggingPriority(.required, for: .horizontal)

        headerRow.orientation = .horizontal
        headerRow.alignment = .centerY
        headerRow.spacing = 6
        headerRow.translatesAutoresizingMaskIntoConstraints = false
        headerRow.addArrangedSubview(profileBadge)
        headerRow.addArrangedSubview(appLabel)

        titleLabel.font = .systemFont(ofSize: 13)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(profileStripe)
        addSubview(imageView)
        addSubview(headerRow)
        addSubview(titleLabel)

        // Marked with a label instead of a colour: colour is reserved for the selection.
        // Black with a white outline stays visible on both light and dark thumbnails.
        activeBadge.configure(text: "Active", color: .black)
        activeBadge.layer?.borderColor = NSColor.white.cgColor
        activeBadge.layer?.borderWidth = 1.5
        activeBadge.translatesAutoresizingMaskIntoConstraints = false
        activeBadge.isHidden = true
        addSubview(activeBadge)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: size),
            heightAnchor.constraint(equalToConstant: Self.itemHeight(for: size)),
            profileStripe.leadingAnchor.constraint(equalTo: leadingAnchor),
            profileStripe.topAnchor.constraint(equalTo: topAnchor),
            profileStripe.bottomAnchor.constraint(equalTo: bottomAnchor),
            profileStripe.widthAnchor.constraint(equalToConstant: 6),
            headerRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 9),
            headerRow.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -7),
            headerRow.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            headerRow.heightAnchor.constraint(equalToConstant: 20),
            profileBadge.widthAnchor.constraint(lessThanOrEqualToConstant: max(60, size * 0.7)),
            titleLabel.leadingAnchor.constraint(equalTo: headerRow.leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
            titleLabel.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 2),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 9),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
            imageView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 7),
            activeBadge.leadingAnchor.constraint(equalTo: imageView.leadingAnchor, constant: 6),
            activeBadge.topAnchor.constraint(equalTo: imageView.topAnchor, constant: 6),
            imageView.heightAnchor.constraint(equalToConstant: Self.thumbnailHeight(for: size))
        ])
    }

    private func apply(window: WindowInfo, isNewWindow: Bool) {
        let profileColor = window.profileName.map(ProfilePalette.color(for:))

        // With a profile the badge is the headline and the app name steps back; without one the
        // app name keeps its usual weight.
        appLabel.stringValue = window.ownerName
        appLabel.font = .systemFont(ofSize: profileColor == nil ? 16 : 12, weight: .semibold)

        profileBadge.isHidden = profileColor == nil
        if let profileName = window.profileName, let profileColor {
            profileBadge.configure(text: profileName, color: profileColor)
        }
        profileStripe.isHidden = profileColor == nil
        profileStripe.layer?.backgroundColor = profileColor?.cgColor

        titleLabel.stringValue = Self.displayTitle(window.title)
        titleLabel.toolTip = window.title

        if isNewWindow {
            imageView.image = window.appIcon
            refreshThumbnail()
        }
        updateSelection()
    }

    /// Chrome repeats the browser and profile in its title; the badge already shows those.
    private static func displayTitle(_ title: String) -> String {
        let segments = title.components(separatedBy: " - ")
        guard segments.count >= 2,
              let browserIndex = segments.lastIndex(where: { segment in
                  ["Google Chrome", "Chromium", "Microsoft Edge", "Brave"].contains { segment.hasPrefix($0) }
              }),
              browserIndex > 0 else { return title }
        return segments[..<browserIndex].joined(separator: " - ")
    }

    /// The selection is the only card filled with a colour. Profile colours stay on the badge and
    /// the stripe, because a tinted card is too easily read as selected.
    private func updateSelection() {
        let fill = isSelected ? theme.accentColor : theme.cardColor
        let text = fill.readableTextColor
        layer?.backgroundColor = fill.cgColor
        layer?.borderColor = NSColor.white.cgColor
        layer?.borderWidth = isSelected ? 3 : 0
        appLabel.textColor = text
        titleLabel.textColor = text.withAlphaComponent(isSelected ? 0.95 : 0.75)
    }

    /// The cached thumbnail (or the app icon) is shown at once; a fresh capture replaces it when
    /// the WindowServer delivers one, so building the panel never waits on screen capture.
    /// Views outlive a session, so this has to be called again whenever the switcher opens.
    func refreshThumbnail() {
        guard showThumbnail else { return }
        let windowID = windowInfo.id
        let cache = ThumbnailCache.shared
        if let cached = cache.cachedImage(for: windowID) {
            imageView.image = cached
        }
        cache.refresh(windowID: windowID, maxAge: 0) { [weak self] image in
            guard let self, self.windowInfo.id == windowID else { return }
            self.imageView.image = image ?? self.windowInfo.appIcon
        }
    }
}

/// A solid, coloured pill with the profile name in it.
final class ProfileBadgeView: NSView {
    private let label = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.masksToBounds = true

        label.font = .systemFont(ofSize: 12, weight: .bold)
        label.textColor = .white
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 7),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: 20)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(text: String, color: NSColor) {
        label.stringValue = text
        layer?.backgroundColor = color.cgColor
        label.textColor = color.readableTextColor
    }
}
