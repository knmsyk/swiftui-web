// Symbol images drawn from the substrate's glyph table (Lucide outlines standing in for SF
// Symbols, as `Image(systemName:)` does in SwiftUIWeb): the 24-unit outline scaled into the
// rect, stroked 2 units wide with round caps.

enum SymbolPainter {
    @MainActor
    static func paint(name: String, in rect: CGRect, color: RGBA, weight: Int, into list: inout DisplayList) {
        guard let (glyph, outline) = SystemSymbolGlyphs.glyph(named: name) else { return }
        // A glyph a host supplied from a font (mode 3): its outline in its own units, filled and
        // fitted into the rect, keeping its proportions.
        if glyph.mode == 3 {
            let (x0, y0, x1, y1) = outline.bounds
            let width = CGFloat(x1 - x0), height = CGFloat(y1 - y0)
            guard width > 0, height > 0, rect.width > 0, rect.height > 0 else { return }
            let k = min(rect.width / width, rect.height / height)
            let ox = rect.midX - (CGFloat(x0) + width / 2) * k, oy = rect.midY - (CGFloat(y0) + height / 2) * k
            var fill = Path()
            var j = 0
            let ops = outline.ops
            func p(_ at: Int) -> CGPoint { CGPoint(x: ox + CGFloat(ops[at]) * k, y: oy + CGFloat(ops[at + 1]) * k) }
            while j < ops.count {
                let op = Int(ops[j]); j += 1
                switch op {
                case 0: fill.move(to: p(j)); j += 2
                case 1: fill.addLine(to: p(j)); j += 2
                case 2: fill.addCurve(to: p(j + 4), control1: p(j), control2: p(j + 2)); j += 6
                default: fill.closeSubpath()
                }
            }
            list.append(.fillPath(fill, color))
            return
        }
        let scale = min(rect.width, rect.height) / 24
        let origin = CGPoint(x: rect.midX - 12 * scale, y: rect.midY - 12 * scale)
        var path = Path()
        var first = Path()
        var i = 0
        var count = 0
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: origin.x + x * scale, y: origin.y + y * scale) }
        while i < outline.ops.count {
            let tag = Int(outline.ops[i]); i += 1
            var target: Path
            let intoFirst = count < outline.firstElement
            target = intoFirst ? first : path
            switch tag {
            case 0: target.move(to: point(outline.ops[i], outline.ops[i + 1])); i += 2; count += 3
            case 1: target.addLine(to: point(outline.ops[i], outline.ops[i + 1])); i += 2; count += 3
            case 2:
                target.addCurve(to: point(outline.ops[i + 4], outline.ops[i + 5]), control1: point(outline.ops[i], outline.ops[i + 1]), control2: point(outline.ops[i + 2], outline.ops[i + 3]))
                i += 6; count += 7
            case 3: target.closeSubpath(); count += 1
            default: break
            }
            if intoFirst { first = target } else { path = target }
        }
        let stroke = StrokeStyle(lineWidth: (weight >= 600 ? 2.5 : 2) * scale, lineCap: .round, lineJoin: .round)
        switch glyph.mode {
        case 1:
            list.append(.fillPath(first, color))
            list.append(.strokePath(first, style: stroke, color))
            list.append(.fillPath(path, color))
            list.append(.strokePath(path, style: stroke, color))
        case 2:
            list.append(.fillPath(first, color))
            list.append(.strokePath(first, style: stroke, color))
            list.append(.strokePath(path, style: stroke, RGBA.white))
        default:
            list.append(.strokePath(first, style: stroke, color))
            list.append(.strokePath(path, style: stroke, color))
        }
    }
}
