// Map selection (iOS 18): `MapSelection`, `MapFeature`, `Map(position:selection:)`, tags on map
// content and `MKMapItemRequest`. The map here draws no selection and has no tappable points of
// interest, so a selection only changes through its binding; the API is accepted so apps build.
import Foundation
import SwiftUI

/// A point of interest, territory or physical feature on the map.
public struct MapFeature: Hashable, Sendable {
    public enum FeatureKind: Hashable, Sendable { case pointOfInterest, territory, physicalFeature }
    public let kind: FeatureKind
    public let title: String?
    public let coordinate: CLLocationCoordinate2D
    public let pointOfInterestCategory: MKPointOfInterestCategory?

    public init(kind: FeatureKind, title: String?, coordinate: CLLocationCoordinate2D, pointOfInterestCategory: MKPointOfInterestCategory? = nil) {
        self.kind = kind; self.title = title; self.coordinate = coordinate; self.pointOfInterestCategory = pointOfInterestCategory
    }

    public static func == (lhs: MapFeature, rhs: MapFeature) -> Bool {
        lhs.kind == rhs.kind && lhs.title == rhs.title
            && lhs.coordinate.latitude == rhs.coordinate.latitude && lhs.coordinate.longitude == rhs.coordinate.longitude
    }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(kind); hasher.combine(title); hasher.combine(coordinate.latitude); hasher.combine(coordinate.longitude)
    }
}

/// What is selected on a map: a value the app tagged its content with, or a map feature.
public struct MapSelection<Value: Hashable>: Hashable {
    public let value: Value?
    public let feature: MapFeature?
    public init(_ value: Value) { self.value = value; feature = nil }
    public init(_ feature: MapFeature) { value = nil; self.feature = feature }
}

extension MapSelection: @unchecked Sendable where Value: Sendable {}

/// The map item for a map feature.
public final class MKMapItemRequest: @unchecked Sendable {
    public let feature: MapFeature?
    public init(feature: MapFeature) { self.feature = feature }

    /// The feature's place as a map item.
    public var mapItem: MKMapItem {
        get async throws {
            guard let feature else { throw MKError(.placemarkNotFound) }
            let item = MKMapItem(coordinate: feature.coordinate, name: feature.title)
            item.pointOfInterestCategory = feature.pointOfInterestCategory
            return item
        }
    }

    public func getMapItem(completionHandler: @escaping @Sendable (MKMapItem?, Error?) -> Void) {
        Task {
            do { completionHandler(try await mapItem, nil) } catch { completionHandler(nil, error) }
        }
    }

    public func cancel() {}
    public var isCancelled: Bool { false }
    public var isLoading: Bool { false }
}

/// Map content with a selection tag (drawn as the content itself).
public struct _TaggedMapContent<Content: MapContent, Tag: Hashable>: MapContent {
    let content: Content
    let tag: Tag
    @MainActor public func _collect(into items: inout [_MapItem]) { content._collect(into: &items) }
}

extension MapContent {
    /// Tags the content with the value a selection binding takes when it is chosen.
    public func tag<V: Hashable>(_ tag: V) -> _TaggedMapContent<Self, V> { _TaggedMapContent(content: self, tag: tag) }
}

/// How a selected map feature shows its details.
public struct MapItemDetailSelectionAccessoryStyle: Sendable {
    public static var automatic: Self { Self() }
    public static var callout: Self { Self() }
    public static var sheet: Self { Self() }
    public static func callout(_ style: MapItemDetailSelectionAccessoryStyle.CalloutStyle) -> Self { Self() }
    public enum CalloutStyle: Sendable { case automatic, full, compact }
}

extension View {
    public func mapFeatureSelectionAccessory(_ style: MapItemDetailSelectionAccessoryStyle? = nil) -> some View { self }
    public func mapFeatureSelectionContent<C: MapContent>(@MapContentBuilder content: @escaping (MapFeature) -> C) -> some View { self }
    public func mapFeatureSelectionDisabled(_ isDisabled: @escaping (MapFeature) -> Bool) -> some View { self }
    public func mapItemDetailSelectionAccessory(_ style: MapItemDetailSelectionAccessoryStyle? = nil) -> some View { self }
}

extension Map {
    /// A map with a bound camera position and a bound selection of tagged content.
    public init<SelectedValue: Hashable>(position: Binding<MapCameraPosition>, bounds: MapCameraBounds? = nil, interactionModes: MapInteractionModes = .all,
                                         selection: Binding<SelectedValue?>, scope: Namespace.ID? = nil, @MapContentBuilder content: () -> Content) {
        self.init(position: position, bounds: bounds, interactionModes: interactionModes, scope: scope, content: content)
    }

    /// A map with a bound camera position and a bound selection of tagged content or map features.
    public init<SelectedValue: Hashable>(position: Binding<MapCameraPosition>, bounds: MapCameraBounds? = nil, interactionModes: MapInteractionModes = .all,
                                         selection: Binding<MapSelection<SelectedValue>?>, scope: Namespace.ID? = nil, @MapContentBuilder content: () -> Content) {
        self.init(position: position, bounds: bounds, interactionModes: interactionModes, scope: scope, content: content)
    }

    /// A map at an initial camera position with a bound selection of tagged content.
    public init<SelectedValue: Hashable>(initialPosition: MapCameraPosition = .automatic, bounds: MapCameraBounds? = nil, interactionModes: MapInteractionModes = .all,
                                         selection: Binding<SelectedValue?>, scope: Namespace.ID? = nil, @MapContentBuilder content: () -> Content) {
        self.init(initialPosition: initialPosition, bounds: bounds, interactionModes: interactionModes, scope: scope, content: content)
    }

    /// A map at an initial camera position with a bound selection of tagged content or map features.
    public init<SelectedValue: Hashable>(initialPosition: MapCameraPosition = .automatic, bounds: MapCameraBounds? = nil, interactionModes: MapInteractionModes = .all,
                                         selection: Binding<MapSelection<SelectedValue>?>, scope: Namespace.ID? = nil, @MapContentBuilder content: () -> Content) {
        self.init(initialPosition: initialPosition, bounds: bounds, interactionModes: interactionModes, scope: scope, content: content)
    }
}
