import AppKit

/// One reading: a name, a large value with its unit, and an optional detail.
struct Tile: Equatable {
    var name: String
    var value: String
    var unit: String = ""
    var detail: String = ""
}

/// The readings, shown as a grid of rounded tiles at the top of the menu.
/// It is one view and not a list of menu items, so nothing in it looks like
/// something to choose.
final class TilesView: NSView {
    private static let margin: CGFloat = 12
    private static let gap: CGFloat = 8
    private static let tileSize = NSSize(width: 112, height: 70)
    private static let messageHeight: CGFloat = 44
    private static let columns = 2

    private var tiles: [Tile] = []
    private var message: String?

    func show(_ tiles: [Tile]) {
        self.tiles = tiles
        message = nil
        resize()
    }

    /// Shown in place of the tiles when there is nothing to read.
    func show(message: String) {
        tiles = []
        self.message = message
        resize()
    }

    init() {
        super.init(frame: .zero)
        autoresizingMask = [.width]
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }

    private func resize() {
        let t = TilesView.self
        let rows = CGFloat((tiles.count + t.columns - 1) / t.columns)
        let content = message != nil ? t.messageHeight : rows * t.tileSize.height + max(0, rows - 1) * t.gap
        let width = 2 * t.margin + CGFloat(t.columns) * t.tileSize.width + CGFloat(t.columns - 1) * t.gap
        setFrameSize(NSSize(width: max(bounds.width, width), height: content + 2 * 6))
        setAccessibilityLabel(message ?? tiles.map {
            "\($0.name): \($0.value) \($0.unit) \($0.detail)"
        }.joined(separator: ", "))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let t = TilesView.self
        let inner = bounds.insetBy(dx: t.margin, dy: 6)

        if let message {
            fillTile(inner)
            let text = NSAttributedString(string: message, attributes: [
                .font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.secondaryLabelColor,
            ])
            let size = text.size()
            text.draw(at: NSPoint(x: inner.midX - size.width / 2, y: inner.midY - size.height / 2))
            return
        }

        let tileWidth = (inner.width - CGFloat(t.columns - 1) * t.gap) / CGFloat(t.columns)
        for (i, tile) in tiles.enumerated() {
            let row = CGFloat(i / t.columns), column = CGFloat(i % t.columns)
            // A last tile on its own takes the whole row.
            let alone = i == tiles.count - 1 && i % t.columns == 0
            let rect = NSRect(
                x: inner.minX + column * (tileWidth + t.gap),
                y: inner.minY + row * (t.tileSize.height + t.gap),
                width: alone ? inner.width : tileWidth, height: t.tileSize.height)
            fillTile(rect)
            draw(tile, in: rect.insetBy(dx: 10, dy: 8))
        }
    }

    private func fillTile(_ rect: NSRect) {
        NSColor.labelColor.withAlphaComponent(0.07).setFill()
        NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10).fill()
    }

    private func draw(_ tile: Tile, in rect: NSRect) {
        let small = NSFont.systemFont(ofSize: 11)
        NSAttributedString(string: tile.name, attributes: [
            .font: small, .foregroundColor: NSColor.secondaryLabelColor,
        ]).draw(at: NSPoint(x: rect.minX, y: rect.minY))

        let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 20, weight: .semibold)
        let line = NSMutableAttributedString(string: tile.value, attributes: [
            .font: valueFont, .foregroundColor: NSColor.labelColor,
        ])
        if !tile.unit.isEmpty {
            line.append(NSAttributedString(string: " " + tile.unit, attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.labelColor,
            ]))
        }
        line.draw(at: NSPoint(x: rect.minX, y: rect.minY + 14))

        if !tile.detail.isEmpty {
            let detail = NSAttributedString(string: tile.detail, attributes: [
                .font: NSFont.systemFont(ofSize: 10), .foregroundColor: NSColor.tertiaryLabelColor,
            ])
            detail.draw(at: NSPoint(x: rect.minX, y: rect.maxY - detail.size().height))
        }
    }
}
