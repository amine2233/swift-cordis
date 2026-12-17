#if canImport(SwiftUI)
import CordisAppKitUI
import SwiftUI

extension NotesScreenModel: ViewProviding {
    public func makeView() -> some View {
        NotesView(model: self)
    }
}

extension WeatherScreenModel: ViewProviding {
    public func makeView() -> some View {
        WeatherView(model: self)
    }
}

extension TimerScreenModel: ViewProviding {
    public func makeView() -> some View {
        TimerView(model: self)
    }
}

extension StatsScreenModel: ViewProviding {
    public func makeView() -> some View {
        StatsView(model: self)
    }
}

extension InspectorScreenModel: ViewProviding {
    public func makeView() -> some View {
        InspectorView(model: self)
    }
}

struct NotesView: View {
    let model: NotesScreenModel
    @State private var draft = ""

    var body: some View {
        List {
            TextField("New note", text: $draft)
                .onSubmit {
                    let text = draft
                    draft = ""
                    Task { await model.add(text) }
                }
            ForEach(model.notes) { note in
                VStack(alignment: .leading) {
                    Text(note.text)
                    if model.showsDates {
                        Text(note.createdAt, format: .dateTime)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .swipeActions {
                    Button("Delete", role: .destructive) {
                        Task { await model.delete(note.id) }
                    }
                }
                .contextMenu {
                    Button("Delete", role: .destructive) {
                        Task { await model.delete(note.id) }
                    }
                }
            }
        }
        .task { await model.observe() }
    }
}

struct WeatherView: View {
    let model: WeatherScreenModel

    var body: some View {
        List {
            Section(model.city) {
                ForEach(model.forecasts) { forecast in
                    LabeledContent("Day \(forecast.day + 1) · \(forecast.condition)") {
                        Text("\(model.temperature(of: forecast)) \(model.unitSymbol)")
                    }
                }
            }
        }
    }
}

struct TimerView: View {
    let model: TimerScreenModel

    var body: some View {
        VStack(spacing: 24) {
            Text(Duration.seconds(model.reading.elapsedSeconds), format: .time(pattern: .minuteSecond))
                .font(.largeTitle)
                .monospacedDigit()
            HStack {
                Button(model.reading.isRunning ? "Pause" : "Start") {
                    Task { await model.toggle() }
                }
                .buttonStyle(.borderedProminent)
                Button("Reset") {
                    Task { await model.reset() }
                }
                .buttonStyle(.bordered)
            }
        }
        .task { await model.observe() }
    }
}

struct StatsView: View {
    let model: StatsScreenModel

    var body: some View {
        List {
            LabeledContent("Notes", value: model.statistics.noteCount, format: .number)
            if model.showsWordCount {
                LabeledContent("Words", value: model.statistics.wordCount, format: .number)
            }
            LabeledContent("Longest note", value: model.statistics.longestNoteLength, format: .number)
        }
        .task { await model.observe() }
    }
}

struct InspectorView: View {
    let model: InspectorScreenModel

    var body: some View {
        List {
            Section("Plugins") {
                ForEach(model.plugins) { plugin in
                    LabeledContent(plugin.name, value: plugin.status)
                }
            }
            Section("Services") {
                ForEach(model.services, id: \.self) { Text($0) }
            }
        }
        .toolbar {
            Button("Refresh", systemImage: "arrow.clockwise") {
                Task { await model.refresh() }
            }
        }
        .task { await model.refresh() }
    }
}
#endif
