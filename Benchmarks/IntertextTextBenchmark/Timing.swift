/// Latency percentiles of one repeated operation, in microseconds.
struct Timing {
    let median: Double
    let p95: Double

    /// Runs `body` `count` times, timing each run separately.
    init(count: Int, _ body: (Int) -> Void) {
        let clock = ContinuousClock()
        var samples: [Double] = []
        samples.reserveCapacity(count)
        for index in 0 ..< count {
            let duration = clock.measure {
                body(index)
            }
            samples.append(Double(duration.components.attoseconds) / 1e12 + Double(duration.components.seconds) * 1e6)
        }
        samples.sort()
        self.median = samples[count / 2]
        self.p95 = samples[count * 95 / 100]
    }

    var description: String {
        return String(format: "%.1f / %.1f", self.median, self.p95)
    }
}
