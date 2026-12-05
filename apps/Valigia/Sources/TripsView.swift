import SwiftUI
import ValigiaCore

struct TripsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.m3) private var m3
    @State private var showNew = false
    @State private var query = ""
    @State private var showArchived = false
    @State private var toDelete: Trip?

    var body: some View {
        let now = Date()
        let sections = model.data.tripSections(now: now)
        let next = model.data.nextTrip(now: now)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if model.data.trips.isEmpty {
                    EmptyStateView(icon: "suitcase.rolling.fill", title: "Nessun viaggio",
                                   message: "Crea un viaggio e scegli i contenitori partendo dai template: zaino, trolley, borsa…")
                    PillButton(title: "Nuovo viaggio", icon: "plus", tones: m3.primaryTones) { showNew = true }
                        .padding(.horizontal, 32)
                } else {
                    if query.isEmpty {
                        ExpressiveHero(overline: ItalianFormat.longDay(now), title: "Viaggi",
                                       subtitle: heroSubtitle(sections, now: now), seedShape: .sunny)
                            .padding(.bottom, 6)
                    }
                    if query.isEmpty, let next {
                        NavigationLink(value: next.id) { NextTripCard(trip: next, now: now) }
                            .buttonStyle(PressableStyle())
                            .contextMenu { menu(for: next) }
                    }
                    let current = filtered(sections.current).filter { !(query.isEmpty && $0.id == next?.id) }
                    if !current.isEmpty {
                        SectionTitle(query.isEmpty ? "Altri viaggi" : "Viaggi", trailing: nil)
                        ForEach(current) { trip in tripLink(trip, now: now) }
                    }
                    let past = filtered(sections.past)
                    if !past.isEmpty {
                        SectionTitle("Passati", trailing: "\(past.count)")
                        ForEach(past) { trip in tripLink(trip, now: now) }
                    }
                    let archived = filtered(sections.archived)
                    if !archived.isEmpty {
                        Button {
                            withAnimation(.snappy) { showArchived.toggle() }
                        } label: {
                            HStack {
                                SectionTitle("Archiviati", trailing: "\(archived.count)")
                                Image(systemName: "chevron.down")
                                    .rotationEffect(.degrees(showArchived ? 180 : 0))
                                    .foregroundStyle(m3.onSurfaceVariant)
                                    .padding(.top, 8)
                            }
                        }
                        .buttonStyle(.plain)
                        if showArchived || !query.isEmpty {
                            ForEach(archived) { trip in tripLink(trip, now: now) }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 110)
        }
        .background(m3.surface)
        .navigationTitle("Viaggi")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "Cerca viaggio o destinazione")
        .overlay(alignment: .bottomTrailing) {
            if !model.data.trips.isEmpty {
                FABMenu(icon: "plus", title: "Viaggio", actions: [
                    .init(title: "I miei viaggi nel mondo", icon: "globe.europe.africa.fill") { model.tripsPath.append(TripsRoute.globe) },
                    .init(title: "Da comprare", icon: "cart.fill") { model.tab = .shopping },
                    .init(title: "Nuovo viaggio", icon: "suitcase.rolling.fill") { showNew = true }
                ])
                .padding(20)
            }
        }
        .sheet(isPresented: $showNew) {
            TripEditorView(mode: .new)
        }
        .navigationDestination(for: UUID.self) { id in
            TripDetailView(tripID: id)
        }
        .navigationDestination(for: ListRef.self) { ref in
            LuggageView(ref: ref)
        }
        .navigationDestination(for: TripsRoute.self) { route in
            switch route {
            case .globe: TravelGlobeView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: TripsRoute.globe) {
                    Image(systemName: "globe.europe.africa.fill")
                }
                .accessibilityLabel("I miei viaggi nel mondo")
            }
        }
        .confirmationDialog("Eliminare il viaggio?", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }), titleVisibility: .visible) {
            Button("Elimina \(toDelete?.name ?? "")", role: .destructive) {
                if let t = toDelete { model.update { $0.deleteTrip(t.id) } }
                toDelete = nil
            }
        } message: {
            Text("Liste, spunte e giri di questo viaggio verranno eliminati. I template non cambiano.")
        }
    }

    private func heroSubtitle(_ sections: (current: [Trip], past: [Trip], archived: [Trip]), now: Date) -> String {
        let countries = TravelMap.summary(model.data, now: now).countries
        var parts = [sections.current.count == 1 ? "1 in programma" : "\(sections.current.count) in programma"]
        if !sections.past.isEmpty { parts.append(sections.past.count == 1 ? "1 fatto" : "\(sections.past.count) fatti") }
        if countries > 0 { parts.append(ItalianFormat.plural(countries, "paese", "paesi")) }
        return parts.joined(separator: " · ")
    }

    private func filtered(_ trips: [Trip]) -> [Trip] {
        let q = TextKey.normalized(query)
        guard !q.isEmpty else { return trips }
        return trips.filter { TextKey.normalized($0.name + " " + $0.destination).contains(q) }
    }

    private func tripLink(_ trip: Trip, now: Date) -> some View {
        NavigationLink(value: trip.id) { TripCard(trip: trip, now: now) }
            .buttonStyle(PressableStyle())
            .contextMenu { menu(for: trip) }
    }

    @ViewBuilder
    private func menu(for trip: Trip) -> some View {
        Button {
            model.update { _ = $0.duplicateTrip(trip.id) }
            model.show("Viaggio duplicato")
        } label: { Label("Duplica", systemImage: "plus.square.on.square") }
        ShareLink(item: TextExport.trip(trip)) { Label("Condividi lista", systemImage: "square.and.arrow.up") }
        Button {
            model.updateTrip(trip.id) { $0.isArchived.toggle() }
        } label: {
            Label(trip.isArchived ? "Ripristina" : "Archivia", systemImage: trip.isArchived ? "tray.and.arrow.up" : "archivebox")
        }
        Button(role: .destructive) { toDelete = trip } label: { Label("Elimina", systemImage: "trash") }
    }
}

/// Large card of the next (or ongoing) trip: big countdown, a progress shape
/// that morphs as the bags fill up, the bags as shapes.
struct NextTripCard: View {
    @Environment(\.m3) private var m3
    let trip: Trip
    let now: Date

    var body: some View {
        let p = trip.progress()
        let fill = TripFillState(trip: trip)
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(headline)
                        .font(.m3LabelLargeEmph)
                        .tracking(1.1)
                        .foregroundStyle(m3.onPrimaryContainer.opacity(0.75))
                    countdown
                }
                Spacer()
                ZStack {
                    M3Shape(.forProgress(p.fraction), rotation: p.fraction * 90)
                        .fill(m3.primary)
                    VStack(spacing: -4) {
                        if p.isComplete {
                            Image(systemName: "checkmark").font(.system(size: 34, weight: .heavy))
                        } else {
                            Text("\(p.percent)").font(.m3HeadlineLargeEmph).monospacedDigit().contentTransition(.numericText())
                            Text("%").font(.m3LabelLargeEmph)
                        }
                    }
                    .foregroundStyle(m3.onPrimary)
                }
                .frame(width: 104, height: 104)
                .animation(.m3SlowSpatial, value: p.fraction)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(trip.name)
                    .font(.m3HeadlineLargeEmph)
                    .foregroundStyle(m3.onPrimaryContainer)
                    .lineLimit(2)
                if !trip.subtitle(now: now).isEmpty {
                    Text(trip.subtitle(now: now))
                        .font(.m3BodyLarge)
                        .foregroundStyle(m3.onPrimaryContainer.opacity(0.85))
                }
            }
            WavyProgressBar(fraction: p.fraction, color: m3.primary, track: m3.onPrimaryContainer.opacity(0.16), height: 14)
            HStack(spacing: 10) {
                if let r = trip.activeRound {
                    Label(r.name, systemImage: r.kind.symbol)
                        .font(.m3LabelLargeEmph)
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .foregroundStyle(m3.onPrimary)
                        .background(m3.primary, in: Capsule())
                }
                Text(p.total == 0 ? "Lista vuota" : "\(p.packed) di \(ItalianFormat.items(p.total))")
                    .font(.m3LabelLarge)
                    .foregroundStyle(m3.onPrimaryContainer)
                Spacer()
                HStack(spacing: -10) {
                    ForEach(fill.luggage.prefix(4)) { bag in
                        ShapeBadge(icon: bag.kind.symbol, tones: m3.tones(bag.colorHex),
                                   shape: bag.isClosed ? .sunny : bag.kind.shape, size: 38, filled: bag.isClosed)
                            .background(M3Shape(bag.isClosed ? .sunny : bag.kind.shape).fill(m3.primaryContainer).padding(-3))
                    }
                }
            }
        }
        .padding(22)
        .background(alignment: .bottomTrailing) {
            M3Shape(.clover4, rotation: 18)
                .fill(m3.onPrimaryContainer.opacity(0.06))
                .frame(width: 220, height: 220)
                .offset(x: 70, y: 80)
        }
        .background(m3.primaryContainer)
        .clipShape(ExpressiveCardShape(big: 44, small: 18))
    }

    @ViewBuilder
    private var countdown: some View {
        switch trip.phase(now: now) {
        case .upcoming(let d):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(d)").font(.m3DisplayLarge).monospacedDigit()
                Text(d == 1 ? "giorno" : "giorni").font(.m3TitleLargeEmph)
            }
            .foregroundStyle(m3.onPrimaryContainer)
        case .ongoing:
            Text("Ci sei!").font(.m3DisplayMedium).foregroundStyle(m3.onPrimaryContainer)
        default:
            Text("Pronti?").font(.m3DisplayMedium).foregroundStyle(m3.onPrimaryContainer)
        }
    }

    private var headline: String {
        switch trip.phase(now: now) {
        case .ongoing: return "IN VIAGGIO"
        case .upcoming(let d): return d == 1 ? "SI PARTE DOMANI" : "ALLA PARTENZA"
        default: return "PROSSIMO VIAGGIO"
        }
    }
}

/// A trip in the lists: shape badge (stable per trip), progress, asymmetric card.
struct TripCard: View {
    @Environment(\.m3) private var m3
    let trip: Trip
    let now: Date

    var body: some View {
        let p = trip.progress()
        let tones = m3.tones(trip.luggage.first?.colorHex ?? Palette.defaultAccent)
        let shape = M3ShapeKind.forKey(trip.id.uuidString)
        let flip = trip.id.uuidString.utf8.first.map { $0 % 2 == 0 } ?? false
        HStack(spacing: 14) {
            ZStack {
                ProgressRing(fraction: p.fraction, color: tones.accent, track: tones.container, lineWidth: 4)
                M3Shape(shape, rotation: 10).fill(tones.container).padding(7)
                if let place = trip.place {
                    Text(place.flag).font(.system(size: 22))
                } else {
                    Image(systemName: trip.luggage.first?.kind.symbol ?? "suitcase.fill")
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundStyle(tones.onContainer)
                }
            }
            .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 3) {
                Text(trip.name)
                    .font(.m3TitleMediumEmph)
                    .foregroundStyle(m3.onSurface)
                    .lineLimit(1)
                Text(trip.subtitle(now: now).isEmpty ? ItalianFormat.plural(trip.luggage.count, "contenitore", "contenitori") : trip.subtitle(now: now))
                    .font(.m3BodySmall)
                    .foregroundStyle(m3.onSurfaceVariant)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 3) {
                Text(p.total == 0 ? "—" : "\(p.percent)%")
                    .font(.m3TitleMediumEmph)
                    .monospacedDigit()
                    .foregroundStyle(p.isComplete ? m3.onPrimary : m3.onSecondaryContainer)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(p.isComplete ? m3.primary : m3.secondaryContainer, in: Capsule())
                if let r = trip.activeRound {
                    Text(r.name).font(.m3LabelSmall).foregroundStyle(m3.onSurfaceVariant)
                }
            }
        }
        .padding(14)
        .background(m3.surfaceContainerLow, in: ExpressiveCardShape(big: 30, small: 12, flip: flip))
        .contentShape(ExpressiveCardShape(big: 30, small: 12, flip: flip))
    }
}
