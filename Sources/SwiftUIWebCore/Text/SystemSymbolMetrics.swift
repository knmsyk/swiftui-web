// The layout size of a symbol image (Docs/elements/Image.md): measured sizes from
// SystemSymbolMetricsTable at the macOS text-style point sizes, 13 pt weights and image scales,
// scaled linearly for anything else.

package enum SystemSymbolMetrics {
    package struct Size: Equatable, Sendable {
        package var width: CGFloat
        package var height: CGFloat
        /// How far the frame's bottom sits below the text baseline.
        package var descent: CGFloat

        package init(width: CGFloat, height: CGFloat, descent: CGFloat) {
            self.width = width
            self.height = height
            self.descent = descent
        }
    }

    /// The measured star at 13 pt, the stand-in for symbols with a glyph but no measurement.
    package static let fallback = Size(width: 16.5, height: 16, descent: 3)

    private static let semiboldIndex = 8, boldIndex = 9, smallIndex = 10, largeIndex = 11, bodyIndex = 3

    /// A symbol's small and large drawings against its medium one: the median over SF Pro's own
    /// symbols, alike in width and height at every weight. The 13 pt frames, measured to the half
    /// point, put a large circle at 1.33.
    private static let smallRatio: CGFloat = 0.791, largeRatio: CGFloat = 1.277

    /// The size of `name` at `pointSize`, `weight` and `scale`, or nil when the symbol was not
    /// measured. Exact at the measured variants; other sizes scale the nearest measured size at
    /// or below linearly, other weights apply the 13 pt ratios and other scales their drawings'
    /// (`smallRatio`, `largeRatio`), all to the half point.
    package static func size(named name: String, pointSize: CGFloat, weight: Font.Weight, scale: Image.Scale, legacy: Bool = false, extended: [String: [Double]] = [:]) -> Size? {
        guard let values = SystemSymbolMetricsTable.values(named: name, legacy: legacy, extended: extended), values.count >= 36 else { return nil }
        return size(values: values, pointSize: pointSize, weight: weight, scale: scale)
    }

    package static func size(values: [Double], pointSize: CGFloat, weight: Font.Weight, scale: Image.Scale) -> Size {
        func entry(_ index: Int) -> Size {
            Size(width: values[3 * index], height: values[3 * index + 1], descent: values[3 * index + 2])
        }
        let weightIndex: Int? = weight.value >= 700 ? boldIndex : weight.value >= 600 ? semiboldIndex : nil
        let lightWeight = weight.value < 400
        let scaleIndex: Int? = scale == .small ? smallIndex : scale == .large ? largeIndex : nil
        if pointSize == 13, !lightWeight {
            switch (weightIndex, scaleIndex) {
            case (nil, nil): return entry(bodyIndex)
            case (let w?, nil): return entry(w)
            case (nil, let s?): return entry(s)
            default: break
            }
        }
        let sizes = SystemSymbolMetricsTable.pointSizes
        let index = sizes.lastIndex(where: { $0 <= pointSize }) ?? 0
        let base = entry(index)
        let factor = pointSize / sizes[index]
        var width = base.width * factor, height = base.height * factor, descent = base.descent * factor
        let body = entry(bodyIndex)
        func apply(_ variant: Size, inverse: Bool = false) {
            guard body.width > 0, body.height > 0 else { return }
            let wr = variant.width / body.width, hr = variant.height / body.height
            width *= inverse ? 1 / wr : wr
            height *= inverse ? 1 / hr : hr
            descent += (variant.descent - body.descent) * factor * (inverse ? -1 : 1)
        }
        if let weightIndex { apply(entry(weightIndex)) } else if lightWeight { apply(entry(semiboldIndex), inverse: true) }
        else if weight.value >= 500 {
            // Medium: half way to semibold.
            let semibold = entry(semiboldIndex)
            if body.width > 0, body.height > 0 {
                width *= (1 + semibold.width / body.width) / 2
                height *= (1 + semibold.height / body.height) / 2
            }
        }
        if let scaleIndex {
            let ratio = scaleIndex == smallIndex ? smallRatio : largeRatio
            width *= ratio
            height *= ratio
            descent += (entry(scaleIndex).descent - body.descent) * factor
        }
        func half(_ v: CGFloat) -> CGFloat { (v * 2).rounded() / 2 }
        return Size(width: half(width), height: half(height), descent: half(descent))
    }
}

/// A symbol's form for the page's language (`textformat` is "あぁ" in Japanese), when a host
/// supplied one as `<name>.<language>`.
package struct _LocalizedSymbol {
    package let glyph: (SymbolGlyph, SymbolGlyphOutline)
    package let base: (SymbolGlyph, SymbolGlyphOutline)?

    /// The frame from the base form's measured one: it keeps the base's margins around the
    /// outline, so it grows by what the outline does. The centre stays, so the descent grows by half.
    package func size(from size: SystemSymbolMetrics.Size, font: ResolvedFont, scale: Image.Scale) -> SystemSymbolMetrics.Size {
        guard let base, glyph.1.unitsPerEm > 0, base.1.unitsPerEm > 0 else { return size }
        let imageScale: CGFloat = switch scale { case .small: 0.783; case .large: 1.29; default: 1 }
        func extent(_ outline: SymbolGlyphOutline) -> (CGFloat, CGFloat) {
            let b = outline.bounds, k = font.size * imageScale / CGFloat(outline.unitsPerEm)
            return (CGFloat(b.2 - b.0) * k, CGFloat(b.3 - b.1) * k)
        }
        let own = extent(glyph.1), from = extent(base.1)
        func half(_ value: CGFloat) -> CGFloat { (value * 2).rounded() / 2 }
        let height = half(max(size.height + own.1 - from.1, 0))
        return SystemSymbolMetrics.Size(width: half(max(size.width + own.0 - from.0, 0)), height: height,
                                        descent: size.descent + (height - size.height) / 2)
    }
}

extension EnvironmentValues {
    /// The supplied form of the symbol `name` for the environment's language, if there is one.
    @MainActor
    package func _localizedSymbol(for name: String) -> _LocalizedSymbol? {
        guard !SystemSymbolGlyphs.supplied.isEmpty,
              let language = locale.identifier.split(whereSeparator: { $0 == "_" || $0 == "-" }).first,
              let glyph = SystemSymbolGlyphs.supplied["\(name).\(language)"] else { return nil }
        return _LocalizedSymbol(glyph: glyph, base: SystemSymbolGlyphs.supplied[name])
    }
}
