import Foundation
import QuartzCore
import os

/// Mereni vykonu mapy (jen Debug, argument `-perfLog`): kolik casu zabere vypocet pinu, srovnani
/// anotaci a zmena vyrezu, a kolik snimku se zaseklo. Souhrn se vypisuje do konzole kazdych 5 s.
/// V Release je `measure` jen zavolani bloku, nic se nemeri.
enum MapPerf {
    #if DEBUG
    static let isOn = ProcessInfo.processInfo.arguments.contains("-perfLog")
    static let signposter = OSSignposter(subsystem: "cz.krechler.spotr", category: "MapPerf")

    private struct Stat { var count = 0; var total = 0.0; var max = 0.0 }
    @MainActor private static var stats: [String: Stat] = [:]
    @MainActor private static var monitor: FrameMonitor?
    #endif

    /// Zmeri blok pod jmenem (cas v ms se pricte do souhrnu).
    @MainActor @inline(__always)
    static func measure<T>(_ name: StaticString, _ block: () -> T) -> T {
        #if DEBUG
        guard isOn else { return block() }
        let state = signposter.beginInterval(name)
        let start = CACurrentMediaTime()
        let result = block()
        let ms = (CACurrentMediaTime() - start) * 1000
        signposter.endInterval(name, state)
        var stat = stats["\(name)"] ?? Stat()
        stat.count += 1
        stat.total += ms
        stat.max = Swift.max(stat.max, ms)
        stats["\(name)"] = stat
        return result
        #else
        return block()
        #endif
    }

    /// Spusti hlidani zaseknutych snimku a pravidelny vypis (jednou, pri startu mapy).
    @MainActor static func start() {
        #if DEBUG
        guard isOn, monitor == nil else { return }
        let started = CACurrentMediaTime()
        monitor = FrameMonitor()
        Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
            MainActor.assumeIsolated { report(since: started) }
        }
        #endif
    }

    #if DEBUG
    @MainActor private static func report(since start: CFTimeInterval) {
        let t = Int(CACurrentMediaTime() - start)
        var line = "MapPerf t=\(t)s"
        for name in stats.keys.sorted() {
            let s = stats[name]!
            line += String(format: " | %@ n=%d sum=%.0fms max=%.1fms", name, s.count, s.total, s.max)
        }
        if let monitor {
            line += String(format: " | frames=%d hitches=%d hitchTime=%.0fms longest=%.0fms",
                           monitor.frames, monitor.hitches, monitor.hitchTime, monitor.longest)
        }
        print(line)
    }

    /// Pocita snimky delsi nez 50 ms (zaseknuti, ktere je videt) a nejdelsi snimek.
    @MainActor private final class FrameMonitor: NSObject {
        var frames = 0
        var hitches = 0
        var hitchTime = 0.0
        var longest = 0.0
        private var last: CFTimeInterval = 0
        private var link: CADisplayLink?

        override init() {
            super.init()
            link = CADisplayLink(target: self, selector: #selector(tick(_:)))
            link?.add(to: .main, forMode: .common)
        }

        @objc private func tick(_ link: CADisplayLink) {
            defer { last = link.timestamp }
            guard last > 0 else { return }
            frames += 1
            let ms = (link.timestamp - last) * 1000
            longest = max(longest, ms)
            if ms > 50 {
                hitches += 1
                hitchTime += ms
            }
        }
    }
    #endif
}
