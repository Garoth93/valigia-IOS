import SwiftUI
import MapKit
import ValigiaCore

/// Apple Maps autocomplete for the place of a trip (city, area, address, place of interest).
@MainActor
@Observable
final class PlaceSearch: NSObject, MKLocalSearchCompleterDelegate {
    var query = ""

    func update() {
        completer.queryFragment = query
        if query.isEmpty { results = [] }
    }
    private(set) var results: [MKLocalSearchCompletion] = []
    private(set) var failed = false
    @ObservationIgnored private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.resultTypes = [.address, .pointOfInterest]
        completer.delegate = self
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let found = completer.results
        Task { @MainActor in
            self.results = found
            self.failed = false
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in self.failed = true }
    }

    /// Resolves a suggestion to coordinates and country.
    func resolve(_ completion: MKLocalSearchCompletion) async -> TripPlace? {
        let request = MKLocalSearch.Request(completion: completion)
        guard let item = try? await MKLocalSearch(request: request).start().mapItems.first else { return nil }
        let mark = item.placemark
        let name = item.name ?? completion.title
        return TripPlace(name: name,
                         detail: completion.subtitle.isEmpty ? (mark.country ?? "") : completion.subtitle,
                         countryCode: mark.isoCountryCode,
                         latitude: mark.coordinate.latitude,
                         longitude: mark.coordinate.longitude)
    }
}

struct PlaceSearchView: View {
    @Environment(\.m3) private var m3
    @Environment(\.dismiss) private var dismiss
    let onPick: (TripPlace) -> Void
    @State private var search = PlaceSearch()
    @State private var resolving = false

    var body: some View {
        @Bindable var search = search
        NavigationStack {
            List {
                if search.query.isEmpty {
                    Text("Cerca una città, una zona, un rifugio, un hotel… Serve per mettere il viaggio sul mappamondo.")
                        .font(.m3BodyMedium).foregroundStyle(m3.onSurfaceVariant)
                        .listRowBackground(Color.clear)
                } else if search.failed && search.results.isEmpty {
                    Text("Ricerca non disponibile: controlla la connessione.")
                        .font(.m3BodyMedium).foregroundStyle(m3.error)
                        .listRowBackground(Color.clear)
                }
                ForEach(search.results, id: \.self) { r in
                    Button {
                        resolving = true
                        Task {
                            if let place = await search.resolve(r) {
                                onPick(place)
                                dismiss()
                            }
                            resolving = false
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.title).font(.m3BodyLarge).foregroundStyle(m3.onSurface)
                            if !r.subtitle.isEmpty {
                                Text(r.subtitle).font(.m3BodySmall).foregroundStyle(m3.onSurfaceVariant)
                            }
                        }
                    }
                    .listRowBackground(m3.surfaceContainerLow)
                }
            }
            .scrollContentBackground(.hidden)
            .background(m3.surface)
            .searchable(text: $search.query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Luogo del viaggio")
            .onChange(of: search.query) { _, _ in search.update() }
            .navigationTitle("Luogo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
                if resolving { ToolbarItem(placement: .topBarTrailing) { ExpressiveLoader(size: 24) } }
            }
        }
    }
}

/// Small map of the trip's place (trip page).
struct TripPlaceCard: View {
    @Environment(\.m3) private var m3
    let place: TripPlace

    var body: some View {
        let coord = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
        ZStack(alignment: .bottomLeading) {
            Map(initialPosition: .region(MKCoordinateRegion(center: coord, latitudinalMeters: 60_000, longitudinalMeters: 60_000)),
                interactionModes: []) {
                Marker(place.name, coordinate: coord)
            }
            .mapStyle(.standard(elevation: .realistic))
            .allowsHitTesting(false)
            HStack(spacing: 6) {
                Text(place.flag)
                VStack(alignment: .leading, spacing: 0) {
                    Text(place.name).font(.m3TitleSmall)
                    if !place.detail.isEmpty { Text(place.detail).font(.m3LabelSmall).foregroundStyle(.secondary) }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: Capsule())
            .padding(10)
        }
        .frame(height: 140)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}
