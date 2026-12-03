import Foundation

// MARK: - "Before leaving" tasks

/// When to be reminded of a task, relative to the departure.
public enum TaskReminder: Codable, Equatable, Hashable, Sendable {
    /// N minutes before the departure moment (e.g. 24 h before for the online check-in).
    case before(minutes: Int)
    /// At a clock time, N days before the departure day (0 = the departure day itself).
    case dayAt(daysBefore: Int, hour: Int, minute: Int)

    /// Presets offered in the editor.
    public static let presets: [TaskReminder] = [
        .dayAt(daysBefore: 7, hour: 19, minute: 0),
        .dayAt(daysBefore: 3, hour: 19, minute: 0),
        .before(minutes: 24 * 60),
        .dayAt(daysBefore: 1, hour: 20, minute: 0),
        .dayAt(daysBefore: 0, hour: 7, minute: 0),
        .before(minutes: 120),
        .before(minutes: 30)
    ]

    public var label: String {
        switch self {
        case .before(let m):
            if m % (24 * 60) == 0 { return m == 24 * 60 ? "24 h prima" : "\(m / (24 * 60)) giorni prima" }
            if m % 60 == 0 { return "\(m / 60) h prima" }
            return "\(m) min prima"
        case .dayAt(let d, let h, let m):
            let time = String(format: "%02d:%02d", h, m)
            switch d {
            case 0: return h < 12 ? "La mattina della partenza (\(time))" : "Il giorno della partenza alle \(time)"
            case 1: return h >= 17 ? "La sera prima (\(time))" : "Il giorno prima alle \(time)"
            case 7: return "Una settimana prima (\(time))"
            default: return "\(d) giorni prima alle \(time)"
            }
        }
    }

    /// The moment of the reminder, given the departure.
    public func fireDate(departure: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .before(let m):
            return departure.addingTimeInterval(-Double(m) * 60)
        case .dayAt(let d, let h, let m):
            guard let day = calendar.date(byAdding: .day, value: -d, to: calendar.startOfDay(for: departure)) else { return nil }
            return calendar.date(bySettingHour: h, minute: m, second: 0, of: day)
        }
    }
}

/// Something to do before leaving (not to pack): online check-in, turn off the gas…
public struct DepartureTask: Codable, Equatable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var note: String
    public var reminder: TaskReminder?
    public var doneAt: Date?

    public var isDone: Bool { doneAt != nil }

    public init(id: UUID = UUID(), title: String, note: String = "", reminder: TaskReminder? = nil, doneAt: Date? = nil) {
        self.id = id
        self.title = title
        self.note = note
        self.reminder = reminder
        self.doneAt = doneAt
    }

    private enum CodingKeys: String, CodingKey { case id, title, note, reminder, doneAt }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        reminder = try? c.decodeIfPresent(TaskReminder.self, forKey: .reminder)
        doneAt = try c.decodeIfPresent(Date.self, forKey: .doneAt)
    }

    /// Copy for a new trip: new id, not done.
    public func freshCopy() -> DepartureTask {
        DepartureTask(title: title, note: note, reminder: reminder)
    }
}

public extension Trip {
    /// Moment the trip starts: the departure time if set, else the start day at 9:00.
    func departureMoment(calendar: Calendar = .current) -> Date? {
        if let departureAt { return departureAt }
        guard let start = startDate else { return nil }
        return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: calendar.startOfDay(for: start))
    }

    var tasksDone: Int { tasks.filter(\.isDone).count }

    mutating func toggleTask(_ id: UUID, at date: Date = Date()) {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[i].doneAt = tasks[i].isDone ? nil : date
    }

    /// Adds copies of the "always to do" tasks, skipping titles already present.
    mutating func addAlwaysTasks(_ always: [DepartureTask]) {
        let existing = Set(tasks.map { TextKey.normalized($0.title) })
        for t in always where !existing.contains(TextKey.normalized(t.title)) {
            tasks.append(t.freshCopy())
        }
    }
}

/// A scheduled task notification.
public struct TaskReminderPlan: Equatable, Sendable {
    public let tripID: UUID
    public let taskID: UUID
    public let fireDate: Date
    public let title: String
    public let body: String
}

public extension ReminderPlanner {
    /// One notification per open task with a reminder, in the future, for trips not archived.
    static func taskPlans(for data: ValigiaData, now: Date, calendar: Calendar = .current) -> [TaskReminderPlan] {
        var out: [TaskReminderPlan] = []
        for trip in data.trips where !trip.isArchived {
            guard let departure = trip.departureMoment(calendar: calendar) else { continue }
            for task in trip.tasks where !task.isDone {
                guard let r = task.reminder, let fire = r.fireDate(departure: departure, calendar: calendar), fire > now else { continue }
                let body = task.note.isEmpty ? "Prima di partire per \(trip.name)." : task.note
                out.append(TaskReminderPlan(tripID: trip.id, taskID: task.id, fireDate: fire, title: task.title, body: body))
            }
        }
        return out.sorted { $0.fireDate < $1.fireDate }
    }
}

public extension SampleContent {
    /// Example "always to do" tasks (editable).
    static func alwaysTasks() -> [DepartureTask] {
        [
            DepartureTask(title: "Check-in online", reminder: .before(minutes: 24 * 60)),
            DepartureTask(title: "Caricare telefono e power bank", reminder: .dayAt(daysBefore: 1, hour: 21, minute: 0)),
            DepartureTask(title: "Svuotare il frigo", reminder: .dayAt(daysBefore: 1, hour: 19, minute: 0)),
            DepartureTask(title: "Annaffiare le piante", reminder: .dayAt(daysBefore: 1, hour: 19, minute: 0)),
            DepartureTask(title: "Chiudere il gas e l'acqua", reminder: .dayAt(daysBefore: 0, hour: 7, minute: 0)),
            DepartureTask(title: "Staccare le prese"),
            DepartureTask(title: "Chiudere le finestre")
        ]
    }
}

// MARK: - Place of a trip

/// Where the trip goes: picked from Apple Maps search (optional).
public struct TripPlace: Codable, Equatable, Hashable, Sendable {
    /// "Chamonix-Mont-Blanc"
    public var name: String
    /// "Alta Savoia, Francia"
    public var detail: String
    /// ISO 3166-1 alpha-2 ("FR"), if known.
    public var countryCode: String?
    public var latitude: Double
    public var longitude: Double

    public init(name: String, detail: String = "", countryCode: String? = nil, latitude: Double, longitude: Double) {
        self.name = name
        self.detail = detail
        self.countryCode = countryCode?.uppercased()
        self.latitude = latitude
        self.longitude = longitude
    }

    private enum CodingKeys: String, CodingKey { case name, detail, countryCode, latitude, longitude }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        detail = try c.decodeIfPresent(String.self, forKey: .detail) ?? ""
        countryCode = try c.decodeIfPresent(String.self, forKey: .countryCode)?.uppercased()
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude) ?? 0
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude) ?? 0
    }

    public var country: Country? { Geo.country(countryCode) }
    public var flag: String { countryCode.map(Geo.flag) ?? "📍" }

    /// "🇫🇷 Chamonix-Mont-Blanc"
    public var label: String { "\(flag) \(name)" }
}

// MARK: - Travel map statistics

/// A country (or a single place when zoomed in) with its trips.
public struct TravelStat: Equatable, Identifiable, Sendable {
    /// Country code, or "place:<lat>,<lon>" for a single place.
    public var id: String
    public var name: String
    public var flag: String
    public var latitude: Double
    public var longitude: Double
    public var tripIDs: [UUID]
    /// Trips already done (past) among them.
    public var doneCount: Int
    /// Days away (done trips only).
    public var days: Int
    public var firstTrip: Date?
    public var isPlace: Bool { id.hasPrefix("place:") }
    public var done: Bool { doneCount > 0 }
}

public enum TravelMap {
    static func tripsWithPlace(_ data: ValigiaData) -> [Trip] {
        data.trips.filter { $0.place != nil && !($0.place!.latitude == 0 && $0.place!.longitude == 0) }
    }

    /// Countries with at least one trip (archived too: they are travels done), most trips first.
    public static func countries(_ data: ValigiaData, now: Date, calendar: Calendar = .current) -> [TravelStat] {
        group(tripsWithPlace(data), now: now, calendar: calendar, key: { $0.place?.countryCode ?? "place:\(coordKey($0.place!))" }) { key, trips in
            if let c = Geo.country(key) { return (c.name, c.flag, c.latitude, c.longitude) }
            let p = trips[0].place!
            return (p.detail.isEmpty ? p.name : p.detail, p.flag, p.latitude, p.longitude)
        }
    }

    /// Single places (trips to the same spot grouped), for the zoomed-in map.
    public static func places(_ data: ValigiaData, now: Date, calendar: Calendar = .current) -> [TravelStat] {
        group(tripsWithPlace(data), now: now, calendar: calendar, key: { "place:\(coordKey($0.place!))" }) { _, trips in
            let p = trips[0].place!
            return (p.name, p.flag, p.latitude, p.longitude)
        }
    }

    /// Same place = coordinates equal at ~1 km.
    static func coordKey(_ p: TripPlace) -> String {
        String(format: "%.2f,%.2f", p.latitude, p.longitude)
    }

    static func group(_ trips: [Trip], now: Date, calendar: Calendar, key: (Trip) -> String, info: (String, [Trip]) -> (String, String, Double, Double)) -> [TravelStat] {
        var groups: [String: [Trip]] = [:]
        var order: [String] = []
        for t in trips {
            let k = key(t)
            if groups[k] == nil { order.append(k) }
            groups[k, default: []].append(t)
        }
        return order.map { k in
            let ts = groups[k]!.sorted { ($0.startDate ?? $0.createdAt) < ($1.startDate ?? $1.createdAt) }
            let (name, flag, lat, lon) = info(k, ts)
            let done = ts.filter { $0.phase(now: now, calendar: calendar) == .past || ($0.isArchived && $0.startDate.map { $0 < now } ?? false) }
            let days = done.reduce(0) { $0 + ($1.durationDays(calendar: calendar) ?? 0) }
            return TravelStat(id: k, name: name, flag: flag, latitude: lat, longitude: lon, tripIDs: ts.map(\.id),
                              doneCount: done.count, days: days, firstTrip: ts.first.flatMap { $0.startDate ?? $0.createdAt })
        }
        .sorted { ($0.tripIDs.count, $0.doneCount, $1.name) > ($1.tripIDs.count, $1.doneCount, $0.name) }
    }

    public struct Summary: Equatable, Sendable {
        public let countries: Int
        public let trips: Int
        public let tripsDone: Int
        public let days: Int
        public let continents: Int
    }

    public static func summary(_ data: ValigiaData, now: Date, calendar: Calendar = .current) -> Summary {
        let cs = countries(data, now: now, calendar: calendar)
        let conts = Set(cs.compactMap { Geo.country($0.id)?.continent })
        return Summary(countries: cs.filter { !$0.isPlace }.count,
                       trips: cs.reduce(0) { $0 + $1.tripIDs.count },
                       tripsDone: cs.reduce(0) { $0 + $1.doneCount },
                       days: cs.reduce(0) { $0 + $1.days },
                       continents: conts.count)
    }
}

/// A list of tasks: the ones of a trip, or the "always to do" list.
public enum TaskListRef: Hashable, Sendable {
    case trip(UUID)
    case always
}

public extension ValigiaData {
    func tasks(at ref: TaskListRef) -> [DepartureTask]? {
        switch ref {
        case .trip(let id): return trip(id)?.tasks
        case .always: return alwaysTasks
        }
    }

    @discardableResult
    mutating func editTasks(at ref: TaskListRef, _ change: (inout [DepartureTask]) -> Void) -> Bool {
        switch ref {
        case .trip(let id): return editTrip(id) { change(&$0.tasks) }
        case .always:
            change(&alwaysTasks)
            return true
        }
    }
}
