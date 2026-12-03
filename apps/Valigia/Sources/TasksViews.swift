import SwiftUI
import ValigiaCore

/// "Before leaving": things to do (not to pack), with reminders tied to the
/// departure. Used for a trip and for the "always to do" list.
struct TasksView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.m3) private var m3
    let ref: TaskListRef

    @State private var quickTitle = ""
    @State private var editing: DepartureTask?
    @State private var creating = false
    @FocusState private var quickFocused: Bool

    private var trip: Trip? {
        if case .trip(let id) = ref { return model.data.trip(id) }
        return nil
    }

    var body: some View {
        let tasks = model.data.tasks(at: ref) ?? []
        List {
            Section {
                header(tasks)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
            }
            Section {
                if tasks.isEmpty {
                    EmptyStateView(icon: "checklist", title: "Niente da fare",
                                   message: "Check-in online, chiudere il gas, staccare le prese, annaffiare le piante: scrivile qui sotto.")
                        .listRowBackground(Color.clear)
                }
                ForEach(tasks) { task in
                    TaskRow(task: task, departure: trip?.departureMoment(), showsCheck: trip != nil) {
                        toggle(task)
                    } onOpen: {
                        editing = task
                    }
                    .listRowBackground(m3.surfaceContainerLow)
                    .swipeActions {
                        Button(role: .destructive) {
                            model.editTasks(ref) { $0.removeAll { $0.id == task.id } }
                        } label: { Label("Elimina", systemImage: "trash") }
                    }
                }
                .onMove { from, to in model.editTasks(ref) { $0.move(fromOffsets: from, toOffset: to) } }
            }
            Color.clear.frame(height: 60).listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(m3.surface)
        .navigationTitle(trip == nil ? "Sempre da fare" : "Prima di partire")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { creating = true } label: { Label("Nuova attività", systemImage: "plus") }
                    if case .trip(let id) = ref {
                        Button {
                            model.updateTrip(id) { $0.addAlwaysTasks(model.data.alwaysTasks) }
                        } label: { Label("Aggiungi quelle «sempre da fare»", systemImage: "pin") }
                        Button {
                            model.editTasks(ref) { list in for i in list.indices { list[i].doneAt = nil } }
                        } label: { Label("Azzera le spunte", systemImage: "arrow.counterclockwise") }
                    }
                } label: { Image(systemName: "ellipsis") }
            }
        }
        .safeAreaInset(edge: .bottom) { quickAdd }
        .sheet(item: $editing) { task in
            TaskEditorView(ref: ref, original: task, departure: trip?.departureMoment())
        }
        .sheet(isPresented: $creating) {
            TaskEditorView(ref: ref, original: nil, departure: trip?.departureMoment())
        }
    }

    @ViewBuilder
    private func header(_ tasks: [DepartureTask]) -> some View {
        if let trip {
            let done = tasks.filter(\.isDone).count
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(done)/\(tasks.count)").font(.m3HeadlineMedium).monospacedDigit().foregroundStyle(m3.onSurface)
                    Text("fatte").font(.m3LabelLarge).foregroundStyle(m3.onSurfaceVariant)
                    Spacer()
                    if let d = trip.departureMoment() {
                        Label(departureLabel(d, hasTime: trip.departureAt != nil), systemImage: "airplane.departure")
                            .font(.m3LabelMedium).foregroundStyle(m3.onSurfaceVariant)
                    }
                }
                WavyProgressBar(fraction: tasks.isEmpty ? 0 : Double(done) / Double(tasks.count), color: m3.tertiary, track: m3.surfaceContainerHighest, height: 10)
                if trip.startDate == nil {
                    Text("Aggiungi le date del viaggio per ricevere i promemoria.")
                        .font(.m3BodySmall).foregroundStyle(m3.onSurfaceVariant)
                }
            }
            .padding(16)
            .background(m3.surfaceContainerLow, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        } else {
            Text("Queste attività vengono copiate in ogni nuovo viaggio, con il loro promemoria (es. «24 h prima» della partenza).")
                .font(.m3BodyMedium).foregroundStyle(m3.onSurfaceVariant)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(m3.surfaceContainerLow, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    private func departureLabel(_ d: Date, hasTime: Bool) -> String {
        let day = ItalianFormat.day(d, year: false)
        return hasTime ? "\(day), \(d.formatted(date: .omitted, time: .shortened))" : day
    }

    private var quickAdd: some View {
        HStack(spacing: 10) {
            TextField("Aggiungi attività…", text: $quickTitle)
                .focused($quickFocused)
                .submitLabel(.done)
                .onSubmit(addQuick)
                .padding(.horizontal, 18)
                .frame(height: 52)
                .background(m3.surfaceContainerHigh, in: Capsule())
            Button {
                if quickTitle.trimmingCharacters(in: .whitespaces).isEmpty { creating = true } else { addQuick() }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(m3.tertiaryTones.onAccent)
                    .frame(width: 52, height: 52)
                    .background(m3.tertiary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PressableStyle())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func addQuick() {
        let t = quickTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        model.editTasks(ref) { $0.append(DepartureTask(title: t)) }
        quickTitle = ""
        quickFocused = true
    }

    private func toggle(_ task: DepartureTask) {
        guard case .trip(let id) = ref else { return }
        if model.data.settings.haptics { task.isDone ? Haptics.light() : Haptics.tick() }
        withAnimation(.snappy) { model.updateTrip(id) { $0.toggleTask(task.id) } }
    }
}

private struct TaskRow: View {
    @Environment(\.m3) private var m3
    let task: DepartureTask
    let departure: Date?
    let showsCheck: Bool
    let onToggle: () -> Void
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if showsCheck {
                Button(action: onToggle) {
                    CheckControl(state: task.isDone ? .done(.packed) : .none, size: 30)
                        .frame(width: 40, height: 44)
                }
                .buttonStyle(.plain)
            } else {
                Image(systemName: "checklist").foregroundStyle(m3.tertiary).frame(width: 30)
            }
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(task.title)
                        .font(.m3BodyLarge)
                        .foregroundStyle(task.isDone ? m3.onSurfaceVariant : m3.onSurface)
                        .strikethrough(task.isDone)
                    if let r = task.reminder {
                        Label(reminderText(r), systemImage: "bell.fill")
                            .font(.m3LabelMedium)
                            .foregroundStyle(isPast(r) && !task.isDone ? m3.error : m3.tertiary)
                    }
                    if !task.note.isEmpty {
                        Text(task.note).font(.m3BodySmall).foregroundStyle(m3.onSurfaceVariant).lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func reminderText(_ r: TaskReminder) -> String {
        guard let departure, let d = r.fireDate(departure: departure) else { return r.label }
        return "\(r.label) · \(ItalianFormat.day(d, year: false)) \(d.formatted(date: .omitted, time: .shortened))"
    }

    private func isPast(_ r: TaskReminder) -> Bool {
        guard let departure, let d = r.fireDate(departure: departure) else { return false }
        return d < Date()
    }
}

/// Title, note and reminder of a task.
struct TaskEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.m3) private var m3
    @Environment(\.dismiss) private var dismiss
    let ref: TaskListRef
    let original: DepartureTask?
    let departure: Date?

    private enum Mode: Hashable { case none, preset(TaskReminder), customDay, customHours }

    @State private var title = ""
    @State private var note = ""
    @State private var mode: Mode = .none
    @State private var daysBefore = 1
    @State private var time = Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var hoursBefore = 3
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Cosa fare (es. Check-in online)", text: $title).font(.m3TitleMedium)
                    TextField("Nota", text: $note, axis: .vertical).lineLimit(1...4)
                }
                .listRowBackground(m3.surfaceContainerLow)

                Section {
                    Picker("Promemoria", selection: $mode) {
                        Text("Nessuno").tag(Mode.none)
                        ForEach(TaskReminder.presets, id: \.self) { r in
                            Text(r.label).tag(Mode.preset(r))
                        }
                        Text("Giorni prima, a un orario…").tag(Mode.customDay)
                        Text("Ore prima della partenza…").tag(Mode.customHours)
                    }
                    .pickerStyle(.navigationLink)
                    if mode == .customDay {
                        Stepper(daysBefore == 0 ? "Il giorno della partenza" : (daysBefore == 1 ? "Il giorno prima" : "\(daysBefore) giorni prima"),
                                value: $daysBefore, in: 0...60)
                        DatePicker("Alle", selection: $time, displayedComponents: .hourAndMinute)
                    }
                    if mode == .customHours {
                        Stepper("\(hoursBefore) h prima", value: $hoursBefore, in: 1...240)
                    }
                    if let r = reminder, let departure, let d = r.fireDate(departure: departure) {
                        Label("\(ItalianFormat.longDay(d)) alle \(d.formatted(date: .omitted, time: .shortened))", systemImage: "bell")
                            .font(.m3BodySmall).foregroundStyle(m3.onSurfaceVariant)
                    }
                } header: { ListHeader(title: "Promemoria") } footer: {
                    Text("Calcolato dalla partenza del viaggio: la data e, se l'hai indicata, l'ora di partenza (altrimenti le 9:00).")
                }
                .listRowBackground(m3.surfaceContainerLow)
            }
            .scrollContentBackground(.hidden)
            .background(m3.surface)
            .navigationTitle(original == nil ? "Nuova attività" : "Attività")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annulla") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva", action: save)
                        .fontWeight(.semibold)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
        }
    }

    private var reminder: TaskReminder? {
        switch mode {
        case .none: return nil
        case .preset(let r): return r
        case .customHours: return .before(minutes: hoursBefore * 60)
        case .customDay:
            let c = Calendar.current.dateComponents([.hour, .minute], from: time)
            return .dayAt(daysBefore: daysBefore, hour: c.hour ?? 20, minute: c.minute ?? 0)
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let original else { return }
        title = original.title
        note = original.note
        guard let r = original.reminder else { return }
        if TaskReminder.presets.contains(r) {
            mode = .preset(r)
            return
        }
        switch r {
        case .before(let m):
            mode = .customHours
            hoursBefore = max(1, m / 60)
        case .dayAt(let d, let h, let m):
            mode = .customDay
            daysBefore = d
            time = Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: Date()) ?? time
        }
    }

    private func save() {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        let r = reminder
        if let original {
            model.editTasks(ref) { list in
                guard let i = list.firstIndex(where: { $0.id == original.id }) else { return }
                list[i].title = t
                list[i].note = note
                list[i].reminder = r
            }
        } else {
            model.editTasks(ref) { $0.append(DepartureTask(title: t, note: note, reminder: r)) }
        }
        if r != nil { Task { await Notifier.requestAuthorization() } }
        dismiss()
    }
}

/// Card in the trip page.
struct TripTasksCard: View {
    @Environment(\.m3) private var m3
    let trip: Trip

    var body: some View {
        let open = trip.tasks.filter { !$0.isDone }
        HStack(spacing: 14) {
            ZStack {
                ProgressRing(fraction: trip.tasks.isEmpty ? 0 : Double(trip.tasksDone) / Double(trip.tasks.count),
                             color: m3.tertiary, track: m3.surfaceContainerHighest, lineWidth: 5)
                Image(systemName: "checklist").font(.system(size: 17, weight: .semibold)).foregroundStyle(m3.tertiary)
            }
            .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text("Prima di partire").font(.m3TitleMedium).foregroundStyle(m3.onSurface)
                Text(subtitle(open)).font(.m3BodySmall).foregroundStyle(m3.onSurfaceVariant).lineLimit(1)
            }
            Spacer()
            Text("\(trip.tasksDone)/\(trip.tasks.count)").font(.m3TitleSmall).monospacedDigit().foregroundStyle(m3.onSurfaceVariant)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(m3.outline)
        }
        .padding(14)
        .background(m3.surfaceContainerLow, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func subtitle(_ open: [DepartureTask]) -> String {
        if trip.tasks.isEmpty { return "Check-in, gas, prese, piante…" }
        if open.isEmpty { return "Tutto fatto ✔" }
        let departure = trip.departureMoment()
        let next = open.compactMap { t -> (DepartureTask, Date)? in
            guard let departure, let d = t.reminder?.fireDate(departure: departure), d > Date() else { return nil }
            return (t, d)
        }.min { $0.1 < $1.1 }
        if let next {
            return "Prossima: \(next.0.title), \(ItalianFormat.relative(next.1, now: Date()))"
        }
        return open.prefix(3).map(\.title).joined(separator: ", ")
    }
}
