// Foundation's `RelativeDateTimeFormatter` where swift-corelibs-foundation leaves it out (Linux,
// Android): the class over swift-foundation's `Date.AnchoredRelativeFormatStyle`, which the
// toolchain's Foundation carries. Apple platforms and wasm (DateFormatStyle.swift) have their own.
#if os(Linux) || os(Android)
import Foundation

open class RelativeDateTimeFormatter: Formatter, @unchecked Sendable {
    public enum DateTimeStyle: Int, Sendable { case numeric = 0, named }
    public enum UnitsStyle: Int, Sendable { case full = 0, spellOut, short, abbreviated }

    open var dateTimeStyle: DateTimeStyle = .numeric
    open var unitsStyle: UnitsStyle = .full
    open var locale: Locale! = .autoupdatingCurrent
    open var calendar: Calendar! = .autoupdatingCurrent
    open var formattingContext: DateFormatter.Context = .unknown

    public override init() { super.init() }
    public required init?(coder: NSCoder) { super.init(coder: coder) }

    open func localizedString(for date: Date, relativeTo referenceDate: Date) -> String {
        let units: Date.RelativeFormatStyle.UnitsStyle = switch unitsStyle {
        case .full: .wide
        case .spellOut: .spellOut
        case .short: .abbreviated
        case .abbreviated: .narrow
        }
        var style = Date.AnchoredRelativeFormatStyle(anchor: date, presentation: dateTimeStyle == .named ? .named : .numeric,
                                                     unitsStyle: units, locale: locale ?? .current, calendar: calendar ?? .current)
        switch formattingContext {
        case .standalone: style.capitalizationContext = .standalone
        case .beginningOfSentence: style.capitalizationContext = .beginningOfSentence
        case .middleOfSentence: style.capitalizationContext = .middleOfSentence
        case .listItem: style.capitalizationContext = .listItem
        default: break
        }
        // The anchored style speaks of its anchor as seen from the date it formats. Apple's
        // formatter takes the largest unit that is not zero and truncates it (119 seconds is
        // "1 minute ago", 90 minutes "1 hour ago", 13 days "last week") where the style rounds,
        // so the reference date moves to the last whole unit before formatting.
        let calendar = self.calendar ?? .current
        let components: [Calendar.Component] = [.year, .month, .weekOfMonth, .day, .hour, .minute, .second]
        let earlier = min(date, referenceDate), later = max(date, referenceDate)
        let difference = calendar.dateComponents(Set(components), from: earlier, to: later)
        for unit in components {
            guard let value = difference.value(for: unit), value != 0 else { continue }
            let whole = calendar.date(byAdding: unit, value: referenceDate < date ? -value : value, to: date) ?? referenceDate
            return style.format(whole)
        }
        return style.format(referenceDate)
    }

    open func localizedString(fromTimeInterval timeInterval: TimeInterval) -> String {
        localizedString(for: Date(timeIntervalSince1970: timeInterval), relativeTo: Date(timeIntervalSince1970: 0))
    }

    open func localizedString(from dateComponents: DateComponents) -> String {
        let calendar = self.calendar ?? .current
        let now = Date()
        guard let date = calendar.date(byAdding: dateComponents, to: now) else { return "" }
        return localizedString(for: date, relativeTo: now)
    }

    open override func string(for obj: Any?) -> String? { (obj as? Date).map { localizedString(for: $0, relativeTo: Date()) } }
}
#endif
