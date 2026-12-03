import SwiftUI
import MapKit
import ValigiaCore

/// Routes of the Viaggi tab besides trip ids and lists.
enum TripsRoute: Hashable {
    case globe
}

/// The world of your trips (same approach as Ricettario's globe): MapKit satellite
/// globe that turns by itself, a glass bubble with flag and number of trips on
/// every country; zooming in, one bubble per place. Tap to fly there and see the trips.
struct TravelGlobeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.m3) private var m3
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let farDistance: Double = 26_000_000
    /// Below this camera distance the single places replace the countries.
    static let placesDistance: Double = 3_500_000

    @State private var position: MapCameraPosition = .camera(MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: 30, longitude: 12),
                                                                      distance: TravelGlobeView.farDistance, heading: 0, pitch: 0))
    @State private var distance: Double = TravelGlobeView.farDistance
    @State private var center = CLLocationCoordinate2D(latitude: 30, longitude: 12)
    @State private var spinning = true
    @State private var spinTask: Task<Void, Never>?
    @State private var selected: TravelStat?

    var body: some View {
        let now = Date()
        let countries = TravelMap.countries(model.data, now: now)
        let places = TravelMap.places(model.data, now: now)
        let shown = distance < Self.placesDistance ? places : countries
        let maxCount = shown.map(\.tripIDs.count).max() ?? 1
        Map(position: $position, interactionModes: .all) {
            ForEach(shown) { p in
                Annotation(p.name, coordinate: CLLocationCoordinate2D(latitude: p.latitude, longitude: p.longitude), anchor: .center) {
                    TravelBubble(stat: p, isSelected: selected?.id == p.id, maxCount: maxCount)
                        .onTapGesture { focus(p) }
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.imagery(elevation: .realistic))
        .mapControls { MapCompass() }
        .ignoresSafeArea(edges: .bottom)
        .onMapCameraChange(frequency: .onEnd) { ctx in
            distance = ctx.camera.distance
            center = ctx.camera.centerCoordinate
        }
        .simultaneousGesture(DragGesture(minimumDistance: 6).onChanged { _ in stopSpin() })
        .simultaneousGesture(MagnifyGesture().onChanged { _ in stopSpin() })
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: distance < Self.placesDistance)
        .overlay(alignment: .top) { header(TravelMap.summary(model.data, now: now), empty: countries.isEmpty) }
        .overlay(alignment: .bottom) { if selected == nil { chips(countries) } }
        .navigationTitle("I miei viaggi nel mondo")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { spinning ? stopSpin() : resetAndSpin() } label: {
                    Image(systemName: spinning ? "pause.fill" : "globe.europe.africa.fill")
                }
                .accessibilityLabel(spinning ? "Ferma la rotazione" : "Torna al globo")
            }
        }
        .sheet(item: $selected, onDismiss: { selected = nil }) { stat in
            TravelPlaceSheet(stat: stat) { id in
                selected = nil
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    model.tab = .trips
                    model.tripsPath.append(id)
                }
            }
            .presentationDetents([.fraction(0.42), .large])
            .presentationBackgroundInteraction(.enabled(upThrough: .fraction(0.42)))
            .presentationCornerRadius(32)
        }
        .onAppear { if spinning { startSpin() } }
        .onDisappear { spinTask?.cancel() }
    }

    // MARK: Overlays

    private func header(_ s: TravelMap.Summary, empty: Bool) -> some View {
        HStack(spacing: 16) {
            stat("\(s.countries)", s.countries == 1 ? "paese" : "paesi")
            stat("\(s.trips)", s.trips == 1 ? "viaggio" : "viaggi")
            stat("\(s.days)", s.days == 1 ? "giorno via" : "giorni via")
            stat("\(s.continents)", s.continents == 1 ? "continente" : "continenti")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: Capsule())
        .padding(.top, 8)
        .overlay(alignment: .bottom) {
            if empty {
                Text("Aggiungi il luogo ai viaggi (Modifica viaggio › Luogo) per vederli sul mappamondo.")
                    .font(.m3LabelLarge)
                    .multilineTextAlignment(.center)
                    .padding(14)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(.horizontal, 24)
                    .offset(y: 90)
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(value).font(.m3TitleLarge).monospacedDigit().contentTransition(.numericText())
            Text(label).font(.m3LabelSmall).foregroundStyle(.secondary)
        }
    }

    private func chips(_ countries: [TravelStat]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(countries.prefix(15)) { p in
                    Button { focus(p) } label: {
                        HStack(spacing: 6) {
                            Text(p.flag)
                            Text(p.name).font(.m3LabelLarge)
                            Text("\(p.tripIDs.count)").font(.m3LabelLarge).monospacedDigit().foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Capsule())
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.bottom, 12)
    }

    // MARK: Camera

    private func focus(_ p: TravelStat) {
        stopSpin()
        let d: Double = p.isPlace ? 600_000 : 3_000_000
        let camera = MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: p.latitude - (p.isPlace ? 1.2 : 4), longitude: p.longitude),
                               distance: d, heading: 0, pitch: p.isPlace ? 35 : 25)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : .easeInOut(duration: 1.8)) { position = .camera(camera) }
        selected = p
    }

    private func resetAndSpin() {
        selected = nil
        withAnimation(.easeInOut(duration: 1.5)) {
            position = .camera(MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: 30, longitude: center.longitude),
                                         distance: Self.farDistance, heading: 0, pitch: 0))
        }
        spinning = true
        startSpin(after: 1.6)
    }

    /// Slow rotation: the camera moves east 30° every 6 s (linear segments).
    private func startSpin(after delay: Double = 0.8) {
        guard !reduceMotion else { spinning = false; return }
        spinTask?.cancel()
        spinning = true
        spinTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(delay))
            var lon = center.longitude
            while !Task.isCancelled && spinning {
                lon += 30
                if lon > 180 { lon -= 360 }
                withAnimation(.linear(duration: 6)) {
                    position = .camera(MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: 30, longitude: lon),
                                                 distance: Self.farDistance, heading: 0, pitch: 0))
                }
                try? await Task.sleep(for: .seconds(6))
            }
        }
    }

    private func stopSpin() {
        guard spinning else { return }
        spinning = false
        spinTask?.cancel()
    }
}

/// Glass bubble with flag and number of trips (bigger with more trips);
/// tinted with the theme color once at least one trip there is done.
struct TravelBubble: View {
    @Environment(\.m3) private var m3
    let stat: TravelStat
    let isSelected: Bool
    let maxCount: Int
    @State private var pulse = false

    var body: some View {
        let share = Double(stat.tripIDs.count) / Double(max(1, maxCount))
        let scale = 0.85 + 0.45 * share
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                Text(stat.flag).font(.system(size: 20 * scale))
                Text("\(stat.tripIDs.count)")
                    .font(.system(size: 15 * scale, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                if stat.isPlace {
                    Text(stat.name).font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.white).lineLimit(1)
                }
            }
            .padding(.horizontal, 10 * scale)
            .padding(.vertical, 6 * scale)
            .glassEffect(.regular.tint((stat.done ? m3.primary : Color.black).opacity(0.45)).interactive(), in: Capsule())
            .overlay(Capsule().strokeBorder(isSelected ? Color.white : .clear, lineWidth: 2))
            Circle()
                .fill(stat.done ? m3.primary : .white)
                .frame(width: 7, height: 7)
                .shadow(color: (stat.done ? m3.primary : .white).opacity(0.9), radius: pulse ? 8 : 3)
        }
        .scaleEffect(isSelected ? 1.15 : 1)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: isSelected)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stat.name): \(ItalianFormat.plural(stat.tripIDs.count, "viaggio", "viaggi"))")
        .accessibilityAddTraits(.isButton)
    }
}

/// Trips of a country or place (sheet over the globe).
struct TravelPlaceSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.m3) private var m3
    let stat: TravelStat
    let onOpen: (UUID) -> Void

    var body: some View {
        let now = Date()
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    Text(stat.flag).font(.system(size: 44))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stat.name).font(.m3HeadlineSmall)
                        Text(subtitle).font(.m3LabelMedium).foregroundStyle(m3.onSurfaceVariant)
                    }
                    Spacer()
                }
                .padding(.top, 18)
                ForEach(stat.tripIDs.compactMap { model.data.trip($0) }) { t in
                    Button { onOpen(t.id) } label: { TripCard(trip: t, now: now) }
                        .buttonStyle(PressableStyle())
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    private var subtitle: String {
        var parts = [ItalianFormat.plural(stat.tripIDs.count, "viaggio", "viaggi")]
        if stat.doneCount > 0 { parts.append(ItalianFormat.plural(stat.days, "giorno via", "giorni via")) }
        if let d = stat.firstTrip { parts.append("primo: \(ItalianFormat.day(d))") }
        return parts.joined(separator: " · ")
    }
}

/// Card in the Statistics page that opens the globe.
struct TravelGlobeCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.m3) private var m3

    var body: some View {
        let s = TravelMap.summary(model.data, now: Date())
        let flags = TravelMap.countries(model.data, now: Date()).prefix(8).map(\.flag).joined(separator: " ")
        HStack(spacing: 14) {
            IconBadge(icon: "globe.europe.africa.fill", tones: m3.primaryTones, size: 52, cookie: true, filled: true)
            VStack(alignment: .leading, spacing: 3) {
                Text("I miei viaggi nel mondo").font(.m3TitleMedium).foregroundStyle(m3.onSurface)
                Text(s.trips == 0 ? "Aggiungi il luogo ai viaggi per vederli sul mappamondo"
                     : "\(ItalianFormat.plural(s.countries, "paese", "paesi")) · \(ItalianFormat.plural(s.trips, "viaggio", "viaggi"))")
                    .font(.m3BodySmall).foregroundStyle(m3.onSurfaceVariant).lineLimit(1)
                if !flags.isEmpty { Text(flags).font(.system(size: 16)).lineLimit(1) }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(m3.outline)
        }
        .padding(14)
        .background(m3.surfaceContainerLow, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}
