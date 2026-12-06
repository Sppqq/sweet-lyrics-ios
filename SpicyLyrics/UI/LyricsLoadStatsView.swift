import SwiftUI

struct LyricsLoadStatsView: View {
    let stats: LyricsLoadStats
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent(String(localized: "Источник"), value: stats.source)
                    LabeledContent(String(localized: "Общее время"), value: duration(stats.elapsed))
                    if let region = stats.region {
                        LabeledContent(String(localized: "Регион сервера"), value: region)
                    }
                }
                Section(String(localized: "Этапы загрузки")) {
                    ForEach(Array(stats.steps.enumerated()), id: \.offset) { _, step in
                        VStack(alignment: .leading, spacing: 4) {
                            LabeledContent(step.stage.title, value: duration(step.elapsed))
                            if let status = step.status {
                                HStack {
                                    Text("HTTP \(String(status))")
                                    if let region = step.region { Text(region) }
                                    if let bytes = step.bytes {
                                        Text(bytes.formatted(.byteCount(style: .file)))
                                    }
                                }
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle(String(localized: "Статистика загрузки"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func duration(_ time: TimeInterval) -> String {
        let milliseconds = (time * 1000).formatted(.number.precision(.fractionLength(0)))
        return String(localized: "\(milliseconds) мс")
    }
}
