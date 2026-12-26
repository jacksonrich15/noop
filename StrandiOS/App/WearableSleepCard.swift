import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// On-demand, read-only comparison. Load only for the selected wake date, off the live HR render path.
struct WearableSleepCard: View {
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var profile: ProfileStore
    @AppStorage("selectedWhoopModel") private var model = WhoopModel.whoop4.rawValue
    let selected: Night?
    let groups: [[CachedSleepSession]]
    let habitual: Int?
    #if DEBUG
    @State private var expanded = CommandLine.arguments.contains("--demo-comparison")
    #else
    @State private var expanded = false
    #endif
    @State private var report: Report?

    private struct Report {
        let coverage: Double
        var result: WearableScores.NightScore?
        var load: WearableScores.Load?
        var hrOnly = false
        var hrvCount = 0
        var carry = 0.0
        var nap = 0.0
    }

    var body: some View {
        if model == WhoopModel.whoop5mg.rawValue && !repo.activeDeviceIsOura {
            NoopCard(tint: StrandPalette.restColor) {
                DisclosureGroup(isExpanded: $expanded) {
                    if expanded {
                        VStack(alignment: .leading, spacing: 10) {
                            if let report {
                                details(report)
                            } else {
                                ProgressView("Reading local records…")
                            }
                        }
                        .font(.subheadline)
                        .foregroundStyle(StrandPalette.textPrimary)
                        .padding(.top, 12)
                        .task(id: taskKey) {
                            report = nil
                            let value = await compare()
                            if !Task.isCancelled { report = value }
                        }
                    }
                } label: {
                    Label("WHOOP 5 · Sleep comparison", systemImage: "moon.stars.fill")
                        .font(StrandFont.headline)
                        .foregroundStyle(StrandPalette.textPrimary)
                }
                .tint(StrandPalette.restColor)
            }
        }
    }

    private var taskKey: String {
        "\(selected?.session.endTs ?? 0)/\(selected?.stages.asleep ?? 0)/\(repo.refreshSeq)/\(profile.hrMax)/\(groups.count)"
    }

    private func duration(_ minutes: Double) -> String {
        let n = Int(minutes.rounded())
        return "\(n / 60)h \(n % 60)m"
    }

    @ViewBuilder private func details(_ value: Report) -> some View {
        let coverage = Int((100 * value.coverage).rounded())
        if let selected {
            Text(Date(timeIntervalSince1970: Double(selected.session.endTs)), style: .date)
                .foregroundStyle(StrandPalette.textSecondary)
        }
        LabeledContent(selected == nil ? "HR coverage · last 12h" : "Overnight HR coverage", value: "\(coverage)%")
        if let result = value.result {
            Divider()
            LabeledContent("Sleep performance", value: "\(Int(result.score.rounded())) / 100")
            LabeledContent("Sleep need", value: duration(result.need))
            if value.carry > 0 { LabeledContent("Prior sleep debt", value: duration(value.carry)) }
            if value.nap > 0 { LabeledContent("Nap credit", value: duration(value.nap)) }
            if let score = result.recovery {
                LabeledContent("Recovery", value: "\(Int(score.rounded())) / 100")
            } else {
                Text("Recovery needs tonight’s HRV and 10 earlier nights with HRV (\(min(value.hrvCount, 10))/10).")
            }
            if let load = value.load {
                LabeledContent("Prior day strain", value: String(format: "%.1f / 21", load.strain))
                HStack {
                    ForEach(0..<6, id: \.self) { i in
                        VStack(spacing: 3) {
                            Text("Z\(i)").foregroundStyle(StrandPalette.textSecondary)
                            Text("\(load.zones[i])").monospacedDigit()
                        }.frame(maxWidth: .infinity)
                    }
                }
                Text("Recorded minutes by heart rate reserve zone.").font(.caption)
            } else {
                Text("Limited daytime data. Sleep need excludes the strain adjustment.")
            }
            if value.coverage == 0 {
                Text("Based on saved summaries. No raw heart rate readings are available for this night.").font(.callout.bold())
            } else if value.hrOnly || coverage < 80 {
                Text("Limited overnight signal. Treat these estimates cautiously.").font(.callout.bold())
            }
        } else {
            Text("No scorable main sleep. Check the connection in Live and finish syncing. Missing time stays unscored.")
        }
        Text("Experimental wearable5.0 estimates use NOOP’s sleep times and personal baseline. Coverage counts minutes with a heart rate reading. Original scores stay unchanged.")
            .font(.caption).foregroundStyle(StrandPalette.textSecondary)
    }

    @MainActor private func compare() async -> Report {
        let end = selected?.session.endTs ?? Int(Date().timeIntervalSince1970)
        let start = selected?.session.effectiveStartTs ?? end - 43200
        let ids = repo.importedReadIds
        let overnight = await repo.hrBuckets(deviceIds: ids, from: start, to: end - 1, bucketSeconds: 60)
        let expected = max(1, (end - 1) / 60 - start / 60 + 1)
        var response = Report(coverage: min(1, Double(overnight.count) / Double(expected)))
        guard let selected, selected.stages.asleep > 0, !Task.isCancelled else { return response }
        let days = repo.days.sorted { $0.day < $1.day }
        let age = profile.age
        let maximum = Double(profile.hrMax)
        let selectedKey = Repository.localDayKey(Date(timeIntervalSince1970: Double(end)))
        // Up to seven preceding scored nights initialize debt. Restrict the window so an old
        // missed week cannot turn into a multiday strain score or roll several days of naps together.
        let earlier = groups.lazy.filter { group in
            guard let t = group.first?.endTs else { return false }
            return Repository.localDayKey(Date(timeIntervalSince1970: Double(t))) < selectedKey
        }.prefix(8)
        var nights: [Night] = Array(earlier).reversed().compactMap {
            SleepModel.mergeDay($0, habitualMidsleepSec: habitual, motionByStart: [:])
        }
        nights.append(selected)
        let accounts = repo.importedSleep
        let workouts = await repo.workoutRows(days: min(365, max(10, (Int(Date().timeIntervalSince1970) - end) / 86400 + 12)))
        var debt = 0.0
        for i in nights.indices {
            guard !Task.isCancelled else { return response }
            let night = nights[i]
            let wake = night.session.endTs
            let onset = night.session.effectiveStartTs
            let key = Repository.localDayKey(Date(timeIntervalSince1970: Double(wake)))
            let previous = days.filter { $0.day < key && ($0.totalSleepMin ?? 0) > 0 }
            let today = days.last { $0.day == key }
            let baseline = AnalyticsEngine.Rest.personalizedNeedHours(
                nightlyHours: previous.suffix(30).compactMap { $0.totalSleepMin.map { $0 / 60 } }, age: age) * 60
            let consistency = accounts[key]?.consistencyPct ?? SleepModel.consistencySeries(
                days: [], sleeps: nights[0...i].map(\.session), importedSleep: [:]).latest
            let hrvs = previous.compactMap(\.avgHrv).filter { $0 > 0 && $0.isFinite }
            let rests = previous.compactMap(\.restingHr).filter { (25...150).contains($0) }.suffix(28)
            var load: WearableScores.Load?
            var nap = 0.0
            if i > 0 {
                let from = nights[i - 1].session.endTs
                let span = onset - from
                if (3600...108000).contains(span) {
                    let blocks = groups.prefix { ($0.last?.endTs ?? 0) >= from }.flatMap { $0 }
                    for block in blocks where block.effectiveStartTs >= from && block.endTs <= onset {
                        nap += SleepView.decodedAsleepMinutes(block.stagesJSON, effectiveStartTs: block.effectiveStartTs)
                    }
                    let hr = await repo.hrBuckets(deviceIds: ids, from: from, to: onset - 1, bucketSeconds: 60)
                    // Require 80% of waking minutes, otherwise omit the load instead of treating gaps as rest.
                    if !rests.isEmpty && Double(hr.count * 60) >= 0.8 * Double(span) {
                        let durations = workouts.compactMap { w -> Double? in
                            guard w.startTs >= from, w.endTs <= onset,
                                  ["weightlifting", "weight training", "strength training", "skiing", "downhill skiing"]
                                    .contains(w.sport.lowercased()) else { return nil }
                            return Double(w.endTs - w.startTs) / 60
                        }
                        load = WearableScores.load(minutes: hr.map(\.bpm),
                            rest: Double(rests.reduce(0, +)) / Double(rests.count), maximum: maximum,
                            liftingOrSkiing: durations)
                    }
                }
            }
            let result = WearableScores.night(asleep: night.stages.asleep, baseline: baseline,
                debtMinutes: debt, nap: nap, strain: load?.strain, consistency: consistency,
                previous: hrvs, hrv: today?.avgHrv, number: previous.count + 1)
            if wake == end {
                response.result = result
                response.load = load
                response.hrvCount = hrvs.count
                response.hrOnly = today?.sleepHrOnly == true
                response.carry = debt
                response.nap = nap
            }
            if let result { debt = result.nextDebt }
        }
        return response
    }
}
