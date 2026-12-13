// `NSPredicate(format:)` where swift-corelibs-foundation marks it unavailable (Linux, Android:
// there is no key-value coding to read the named keys with). The predicate is made, so code that
// hands one to an API (Photos fetch options) builds and runs; it cannot read the format, so it
// matches every object, as those APIs here match every object anyway.
#if os(Linux) || os(Android)
import Foundation

extension NSPredicate {
    public convenience init(format predicateFormat: String, _ args: any CVarArg...) {
        self.init(value: true)
    }

    public convenience init(format predicateFormat: String, argumentArray arguments: [Any]?) {
        self.init(value: true)
    }
}
#endif
