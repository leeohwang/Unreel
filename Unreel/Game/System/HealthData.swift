import Foundation
import HealthKit

/// Reads sleep and activity from Apple Health. Never writes to it, and nothing read here leaves the phone.
///
/// Trackers such as Apple Watch, WHOOP and Garmin all reach the game this way.
/// Everything fails soft: no data, no permission and no Health app all look the same.
enum HealthData {
    private static let store = HKHealthStore()
    private static let askedKey = "nectar.healthAsked"

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Whether the user has been through Apple's permission screen. Apple Health
    /// doesn't reveal what they chose there.
    static var hasAsked: Bool { UserDefaults.standard.bool(forKey: askedKey) }

    // MARK: Permission

    /// Shows Apple's permission screen (only the first time). Returns whether it
    /// was completed, which says nothing about what the user allowed.
    static func requestAccess() async -> Bool {
        guard isAvailable else { return false }
        let read: Set<HKObjectType> = [
            HKCategoryType(.sleepAnalysis),
            HKQuantityType(.heartRateVariabilitySDNN),
            HKQuantityType(.restingHeartRate),
            HKQuantityType(.stepCount),
            HKObjectType.workoutType(),
        ]
        do {
            try await store.requestAuthorization(toShare: Set<HKSampleType>(), read: read)
            UserDefaults.standard.set(true, forKey: askedKey)
            return true
        } catch {
            return false
        }
    }

    private static var canRead: Bool { isAvailable && hasAsked }

    // MARK: Sleep

    /// The main sleep of the night before the current game day, or nil if there is none to read.
    static func lastNight(now: Date) async -> SleepSummary? {
        guard canRead else { return nil }
        // From 6 pm the evening before to 6 pm today, so that a new night isn't mistaken for last night.
        let dayStart = gameDayStart(now)
        let from = dayStart.addingTimeInterval(-10 * 3600)
        let to = min(now, dayStart.addingTimeInterval(14 * 3600))
        let sleepSamples = await samples(of: HKCategoryType(.sleepAnalysis), from: from, to: to)
            .compactMap { $0 as? HKCategorySample }
        guard let night = mainSleep(in: sleepSamples), now.timeIntervalSince(night.end) <= 18 * 3600 else { return nil }

        let ms = HKUnit.secondUnit(with: .milli)
        let bpm = HKUnit.count().unitDivided(by: .minute())
        let hrvType = HKQuantityType(.heartRateVariabilitySDNN)
        let restingType = HKQuantityType(.restingHeartRate)
        let baselineStart = night.start.addingTimeInterval(-14 * 86400)

        let hrv = await average(hrvType, unit: ms, from: night.start, to: night.end)
        let hrvBaseline = await average(hrvType, unit: ms, from: baselineStart, to: night.start)
        let resting = await samples(of: restingType, from: now.addingTimeInterval(-86400), to: now, newestOnly: true)
            .compactMap { $0 as? HKQuantitySample }.first?.quantity.doubleValue(for: bpm)
        let restingBaseline = await average(restingType, unit: bpm, from: baselineStart, to: night.start)

        return SleepSummary(source: .health, bedtime: night.start, wake: night.end, asleepSeconds: night.asleep,
                            hrv: hrv, restingHR: resting, hrvBaseline: hrvBaseline, restingHRBaseline: restingBaseline)
    }

    private struct Session {
        var start: Date
        var end: Date
        var asleep: TimeInterval
    }

    /// Picks one tracker's main sleep. Trackers that record sleep stages are preferred over
    /// ones that only estimate, and two trackers are never added together.
    private static func mainSleep(in samples: [HKCategorySample]) -> Session? {
        let stages: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue,
        ]
        let asleep = stages.union([HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue])
        let bySource = Dictionary(grouping: samples.filter { asleep.contains($0.value) },
                                  by: { $0.sourceRevision.source.bundleIdentifier })

        var staged: [Session] = []
        var estimated: [Session] = []
        for group in bySource.values {
            guard let session = longestSession(group), session.asleep >= 3 * 3600 else { continue }
            if group.contains(where: { stages.contains($0.value) }) {
                staged.append(session)
            } else {
                estimated.append(session)
            }
        }
        return (staged.isEmpty ? estimated : staged).max { $0.asleep < $1.asleep }
    }

    /// Joins sleep separated by less than an hour into sessions, counting overlaps
    /// once, and returns the one with the most sleep. The rest are naps.
    private static func longestSession(_ samples: [HKCategorySample]) -> Session? {
        var sessions: [Session] = []
        for sample in samples.sorted(by: { $0.startDate < $1.startDate }) {
            let start = sample.startDate
            let end = sample.endDate
            if var last = sessions.last, start.timeIntervalSince(last.end) < 3600 {
                last.asleep += max(0, end.timeIntervalSince(max(start, last.end)))
                last.end = max(last.end, end)
                sessions[sessions.count - 1] = last
            } else {
                sessions.append(Session(start: start, end: end, asleep: end.timeIntervalSince(start)))
            }
        }
        return sessions.max { $0.asleep < $1.asleep }
    }

    // MARK: Activity

    static func stepsToday(now: Date) async -> Int {
        guard canRead else { return 0 }
        let sum = await statistics(HKQuantityType(.stepCount), options: .cumulativeSum, from: gameDayStart(now), to: now) {
            $0.sumQuantity()?.doubleValue(for: .count())
        }
        return Int(sum ?? 0)
    }

    static func workedOutToday(now: Date) async -> Bool {
        guard canRead else { return false }
        let start = gameDayStart(now)
        return await samples(of: HKObjectType.workoutType(), from: start, to: now)
            .compactMap { $0 as? HKWorkout }
            .contains { $0.startDate >= start && $0.duration >= 10 * 60 }
    }

    // MARK: Queries

    /// 4 am on the current game day.
    private static func gameDayStart(_ now: Date) -> Date {
        GameState.dayEnd(of: now).addingTimeInterval(-86400)
    }

    private static func samples(of type: HKSampleType, from: Date, to: Date, newestOnly: Bool = false) async -> [HKSample] {
        await withCheckedContinuation { (continuation: CheckedContinuation<[HKSample], Never>) in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: HKQuery.predicateForSamples(withStart: from, end: to, options: []),
                limit: newestOnly ? 1 : HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
            ) { _, results, _ in
                continuation.resume(returning: results ?? [])
            }
            store.execute(query)
        }
    }

    private static func average(_ type: HKQuantityType, unit: HKUnit, from: Date, to: Date) async -> Double? {
        await statistics(type, options: .discreteAverage, from: from, to: to) {
            $0.averageQuantity()?.doubleValue(for: unit)
        }
    }

    private static func statistics(_ type: HKQuantityType, options: HKStatisticsOptions, from: Date, to: Date,
                                   value: @escaping (HKStatistics) -> Double?) async -> Double? {
        await withCheckedContinuation { (continuation: CheckedContinuation<Double?, Never>) in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: HKQuery.predicateForSamples(withStart: from, end: to, options: .strictStartDate),
                options: options
            ) { _, result, _ in
                continuation.resume(returning: result.flatMap(value))
            }
            store.execute(query)
        }
    }
}
