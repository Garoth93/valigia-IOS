import XCTest
@testable import ValigiaCore

final class DepartureTaskTests: XCTestCase {
    let cal = Synthetic.calendar

    func testReminderFireDatesAndLabels() {
        let dep = Synthetic.date(2026, 7, 10, 14, 30)
        XCTAssertEqual(TaskReminder.before(minutes: 24 * 60).fireDate(departure: dep, calendar: cal), Synthetic.date(2026, 7, 9, 14, 30))
        XCTAssertEqual(TaskReminder.before(minutes: 120).fireDate(departure: dep, calendar: cal), Synthetic.date(2026, 7, 10, 12, 30))
        XCTAssertEqual(TaskReminder.dayAt(daysBefore: 1, hour: 20, minute: 0).fireDate(departure: dep, calendar: cal), Synthetic.date(2026, 7, 9, 20, 0))
        XCTAssertEqual(TaskReminder.dayAt(daysBefore: 0, hour: 7, minute: 0).fireDate(departure: dep, calendar: cal), Synthetic.date(2026, 7, 10, 7, 0))
        XCTAssertEqual(TaskReminder.before(minutes: 24 * 60).label, "24 h prima")
        XCTAssertEqual(TaskReminder.before(minutes: 120).label, "2 h prima")
        XCTAssertEqual(TaskReminder.before(minutes: 3 * 24 * 60).label, "3 giorni prima")
        XCTAssertEqual(TaskReminder.dayAt(daysBefore: 1, hour: 20, minute: 0).label, "La sera prima (20:00)")
        XCTAssertEqual(TaskReminder.dayAt(daysBefore: 0, hour: 7, minute: 0).label, "La mattina della partenza (07:00)")
        XCTAssertEqual(TaskReminder.dayAt(daysBefore: 7, hour: 19, minute: 0).label, "Una settimana prima (19:00)")
        XCTAssertEqual(Set(TaskReminder.presets).count, TaskReminder.presets.count)
    }

    func testDepartureMomentAndTaskPlans() {
        var data = ValigiaData()
        var trip = Trip(name: "Mare TEST", startDate: Synthetic.date(2026, 7, 10, 0, 0), tasks: [
            DepartureTask(title: "Check-in TEST", reminder: .before(minutes: 24 * 60)),
            DepartureTask(title: "Gas TEST", note: "rubinetto", reminder: .dayAt(daysBefore: 0, hour: 7, minute: 0)),
            DepartureTask(title: "Prese TEST"),
            DepartureTask(title: "Fatto TEST", reminder: .before(minutes: 60), doneAt: Synthetic.date(2026, 7, 1))
        ])
        // No time: start day at 9:00.
        XCTAssertEqual(trip.departureMoment(calendar: cal), Synthetic.date(2026, 7, 10, 9, 0))
        data.trips = [trip]
        var plans = ReminderPlanner.taskPlans(for: data, now: Synthetic.date(2026, 7, 1), calendar: cal)
        XCTAssertEqual(plans.map(\.title), ["Check-in TEST", "Gas TEST"])
        XCTAssertEqual(plans[0].fireDate, Synthetic.date(2026, 7, 9, 9, 0))
        XCTAssertEqual(plans[0].body, "Prima di partire per Mare TEST.")
        XCTAssertEqual(plans[1].body, "rubinetto")
        // With a departure time, relative reminders follow it.
        trip.departureAt = Synthetic.date(2026, 7, 10, 6, 15)
        data.trips = [trip]
        plans = ReminderPlanner.taskPlans(for: data, now: Synthetic.date(2026, 7, 1), calendar: cal)
        XCTAssertEqual(plans.map(\.title), ["Check-in TEST", "Gas TEST"])
        XCTAssertEqual(plans[0].fireDate, Synthetic.date(2026, 7, 9, 6, 15))
        // Past reminders and archived trips: nothing.
        XCTAssertEqual(ReminderPlanner.taskPlans(for: data, now: Synthetic.date(2026, 7, 10, 7, 30), calendar: cal).count, 0)
        data.trips[0].isArchived = true
        XCTAssertTrue(ReminderPlanner.taskPlans(for: data, now: Synthetic.date(2026, 7, 1), calendar: cal).isEmpty)
    }

    func testToggleCopyAndAlwaysTasks() {
        var data = ValigiaData()
        data.installSamplesIfNeeded(now: Synthetic.date(2026, 1, 1))
        XCTAssertFalse(data.alwaysTasks.isEmpty)
        let id = data.createTrip(TripDraft(name: "V", startDate: Synthetic.date(2026, 3, 1)))
        var trip = data.trip(id)!
        XCTAssertEqual(trip.tasks.map(\.title), data.alwaysTasks.map(\.title))
        XCTAssertTrue(Set(trip.tasks.map(\.id)).isDisjoint(with: data.alwaysTasks.map(\.id)))
        trip.toggleTask(trip.tasks[0].id, at: Synthetic.date(2026, 2, 28))
        XCTAssertEqual(trip.tasksDone, 1)
        trip.toggleTask(trip.tasks[0].id)
        XCTAssertEqual(trip.tasksDone, 0)
        trip.addAlwaysTasks([DepartureTask(title: "check-in online"), DepartureTask(title: "Nuova TEST")])
        XCTAssertEqual(trip.tasks.filter { $0.title == "Nuova TEST" }.count, 1)
        XCTAssertEqual(trip.tasks.count, data.alwaysTasks.count + 1, "same title (case/accents) not added twice")
        // Editing by reference.
        data.editTasks(at: .always) { $0.append(DepartureTask(title: "Sempre TEST")) }
        XCTAssertEqual(data.tasks(at: .always)?.last?.title, "Sempre TEST")
        XCTAssertTrue(data.editTasks(at: .trip(id)) { $0.removeAll() })
        XCTAssertEqual(data.tasks(at: .trip(id))?.count, 0)
        XCTAssertFalse(data.editTasks(at: .trip(UUID())) { $0.removeAll() })
        data.editTasks(at: .trip(id)) { $0 = trip.tasks }
        // Without tasks.
        let id2 = data.createTrip(TripDraft(name: "V2", includeAlwaysTasks: false))
        XCTAssertTrue(data.trip(id2)!.tasks.isEmpty)
        // Duplicate trip: tasks copied, not done.
        data.editTrip(id) { $0.toggleTask($0.tasks[0].id) }
        let dup = data.duplicateTrip(id)!
        XCTAssertEqual(data.trip(dup)!.tasks.count, data.trip(id)!.tasks.count)
        XCTAssertEqual(data.trip(dup)!.tasksDone, 0)
    }

    func testOldDataGetsTaskSamplesOnce() throws {
        let old = #"{"samplesInstalled":true,"trips":[{"name":"Vecchio"}]}"#
        var d = try JSONFileStore<ValigiaData>.decoder.decode(ValigiaData.self, from: Data(old.utf8))
        XCTAssertTrue(d.alwaysTasks.isEmpty)
        XCTAssertTrue(d.trips[0].tasks.isEmpty)
        XCTAssertNil(d.trips[0].place)
        d.installSamplesIfNeeded()
        XCTAssertFalse(d.alwaysTasks.isEmpty)
        XCTAssertTrue(d.templates.isEmpty, "templates not reinstalled")
        d.alwaysTasks = []
        d.installSamplesIfNeeded()
        XCTAssertTrue(d.alwaysTasks.isEmpty, "only once")
    }

    func testReminderCodableAndShareText() throws {
        let tasks = [DepartureTask(title: "A", reminder: .before(minutes: 90)), DepartureTask(title: "B", reminder: .dayAt(daysBefore: 1, hour: 20, minute: 0)), DepartureTask(title: "C")]
        let raw = try JSONFileStore<[DepartureTask]>.encoder().encode(tasks)
        XCTAssertEqual(try JSONFileStore<[DepartureTask]>.decoder.decode([DepartureTask].self, from: raw), tasks)
        // Unknown reminder format: task kept, reminder dropped.
        let weird = #"[{"title":"X","reminder":{"strano":{}}}]"#
        let d = try JSONFileStore<[DepartureTask]>.decoder.decode([DepartureTask].self, from: Data(weird.utf8))
        XCTAssertEqual(d[0].title, "X")
        XCTAssertNil(d[0].reminder)

        var trip = Trip(name: "V", tasks: [DepartureTask(title: "Check-in TEST"), DepartureTask(title: "Gas TEST", doneAt: Synthetic.date(2026, 1, 1))])
        let text = TextExport.trip(trip)
        XCTAssertTrue(text.contains("▸ Prima di partire\n☐ Check-in TEST\n☑ Gas TEST"))
        XCTAssertFalse(TextExport.trip(trip, options: .init(onlyMissing: true)).contains("Gas TEST"))
        trip.startDate = Synthetic.date(2026, 7, 10)
        XCTAssertTrue(ReminderPlanner.plan(trip: trip, fireDate: Date()).body.hasSuffix("E 1 cosa da fare prima di partire."))
        var data = ValigiaData(trips: [trip])
        data.trips[0].luggage = [Luggage(name: "Z", items: [Item(name: "x")])]
        XCTAssertEqual(WidgetSnapshot(data: data, now: Synthetic.date(2026, 7, 1), calendar: Synthetic.calendar).trip?.tasksLeft, 1)
    }
}

final class TravelMapTests: XCTestCase {
    let cal = Synthetic.calendar

    private func trip(_ name: String, _ place: TripPlace?, start: Date?, end: Date? = nil) -> Trip {
        Trip(name: name, startDate: start, endDate: end, createdAt: Synthetic.date(2026, 1, 1), place: place)
    }

    func testGeoTable() {
        XCTAssertEqual(Geo.country("fr")?.name, "Francia")
        XCTAssertEqual(Geo.country("IT")?.flag, "🇮🇹")
        XCTAssertNil(Geo.country("ZZ"))
        XCTAssertEqual(Geo.flag("se"), "🇸🇪")
        XCTAssertEqual(Geo.flag("1x"), "🏳️")
        XCTAssertGreaterThan(Geo.countries.count, 190)
        XCTAssertEqual(Set(Geo.countries.map(\.code)).count, Geo.countries.count)
    }

    func testPlaceCodableAndLabel() throws {
        let p = TripPlace(name: "Lago TEST", detail: "Regione TEST, Francia", countryCode: "fr", latitude: 45.9, longitude: 6.87)
        XCTAssertEqual(p.countryCode, "FR")
        XCTAssertEqual(p.label, "🇫🇷 Lago TEST")
        let raw = try JSONFileStore<TripPlace>.encoder().encode(p)
        XCTAssertEqual(try JSONFileStore<TripPlace>.decoder.decode(TripPlace.self, from: raw), p)
        XCTAssertEqual(TripPlace(name: "x", latitude: 1, longitude: 1).flag, "📍")
    }

    func testCountriesPlacesAndSummary() {
        let now = Synthetic.date(2026, 6, 1)
        let a = TripPlace(name: "Città A TEST", countryCode: "FR", latitude: 45.90, longitude: 6.87)
        let a2 = TripPlace(name: "Città A TEST bis", countryCode: "FR", latitude: 45.901, longitude: 6.871)
        let b = TripPlace(name: "Città B TEST", countryCode: "FR", latitude: 43.3, longitude: 5.4)
        let c = TripPlace(name: "Città C TEST", countryCode: "SE", latitude: 59.3, longitude: 18.1)
        let noCountry = TripPlace(name: "Isola TEST", detail: "Oceano TEST", latitude: -10, longitude: 140)
        var data = ValigiaData()
        data.trips = [
            trip("1", a, start: Synthetic.date(2026, 1, 10), end: Synthetic.date(2026, 1, 12)),
            trip("2", a2, start: Synthetic.date(2026, 3, 1), end: Synthetic.date(2026, 3, 1)),
            trip("3", b, start: Synthetic.date(2026, 9, 1)),
            trip("4", c, start: Synthetic.date(2026, 2, 1), end: Synthetic.date(2026, 2, 4)),
            trip("5", noCountry, start: nil),
            trip("6", nil, start: Synthetic.date(2026, 1, 1)),
            trip("7", TripPlace(name: "zero", latitude: 0, longitude: 0), start: nil)
        ]
        let countries = TravelMap.countries(data, now: now, calendar: cal)
        XCTAssertEqual(countries.map(\.id), ["FR", "SE", "place:-10.00,140.00"])
        XCTAssertEqual(countries[0].name, "Francia")
        XCTAssertEqual(countries[0].tripIDs.count, 3)
        XCTAssertEqual(countries[0].doneCount, 2, "the September trip is not done yet")
        XCTAssertEqual(countries[0].days, 3 + 1)
        XCTAssertTrue(countries[0].done)
        XCTAssertEqual(countries[2].name, "Oceano TEST")
        XCTAssertFalse(countries[2].done)

        let places = TravelMap.places(data, now: now, calendar: cal)
        XCTAssertEqual(places.count, 4, "same spot (~1 km) grouped")
        XCTAssertEqual(places.first?.tripIDs.count, 2)
        XCTAssertEqual(places.first?.name, "Città A TEST")

        let s = TravelMap.summary(data, now: now, calendar: cal)
        XCTAssertEqual(s, TravelMap.Summary(countries: 2, trips: 5, tripsDone: 3, days: 4 + 4, continents: 1))
    }
}
