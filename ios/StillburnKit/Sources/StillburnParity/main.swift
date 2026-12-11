// StillburnParity (A; architecture.md 4.3): the Swift rules against web/js in JavaScriptCore, over random cases.
//
//   swift run StillburnParity [--cases 100000] [--seed 20261210] [--only <fn>[,<fn>...]] [--repo <dir>] [--list]
//
// Each function gets `--cases` cases; the four that read the local clock get that many in each of the eleven zones.
// The run makes the bundle with node (ios/tools/parity/bundle.mjs), then runs one job per function and zone, each in
// a process of its own started with TZ set to the zone (a JSContext reads the zone its process started in, and never
// follows a change), as many at once as there are cores. It prints each function's count and the first differences,
// and exits 1 on any difference or failure. It is not part of `swift test`: A runs it before landing, and the lead
// after web changes to safety.js or bounds.js. A job alone: `--worker <fn> --zone <zone> --bundle <file>`.

import Foundation
import StillburnRules

// MARK: - Arguments

struct Options {
    var cases = 100_000
    var seed: UInt32 = 20_261_210
    var only: Set<String>?
    var repo: URL?
    var list = false
    var worker: String?
    var zone = "UTC"
    var bundle: String?

    init(_ args: [String]) throws {
        var i = 0
        func value() throws -> String {
            i += 1
            guard i < args.count else { throw ParityError("\(args[i - 1]) needs a value") }
            return args[i]
        }
        while i < args.count {
            switch args[i] {
            case "--cases": guard let n = Int(try value()), n > 0 else { throw ParityError("--cases takes a positive number") }; cases = n
            case "--seed": guard let s = UInt32(try value()) else { throw ParityError("--seed takes a number below 2^32") }; seed = s
            case "--only": only = Set(try value().split(separator: ",").map(String.init))
            case "--repo": repo = URL(fileURLWithPath: try value())
            case "--list": list = true
            case "--worker": worker = try value()
            case "--zone": zone = try value()
            case "--bundle": bundle = try value()
            case "-h", "--help":
                print("usage: StillburnParity [--cases N] [--seed S] [--only fn,...] [--repo dir] [--list]")
                exit(0)
            default: throw ParityError("unknown argument \(args[i])")
            }
            i += 1
        }
    }
}

/// The repository: --repo, or the folder above the current one that holds web/js/rules.js.
func findRepo(_ given: URL?) throws -> URL {
    if let g = given { return g.standardizedFileURL }
    var dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).standardizedFileURL
    while dir.path != "/" {
        if FileManager.default.fileExists(atPath: dir.appendingPathComponent("web/js/rules.js").path),
           FileManager.default.fileExists(atPath: dir.appendingPathComponent("ios/tools/parity/bundle.mjs").path) { return dir }
        dir.deleteLastPathComponent()
    }
    throw ParityError("no repository above the current folder; pass --repo")
}

func fixturesFolder(_ repo: URL) -> URL { repo.appendingPathComponent("ios/StillburnKit/Tests/StillburnRulesTests/Fixtures") }

func write(_ s: String) { FileHandle.standardOutput.write(Data((s + "\n").utf8)) }
func fail(_ s: String) -> Never { FileHandle.standardError.write(Data("StillburnParity: \(s)\n".utf8)); exit(2) }

// MARK: - One job: a function in a zone, in this process

/// Writes `diff {...}` for the first ten differences and `done {...}` at the end, for the run that started it.
func runJob(_ o: Options, fn: String) throws -> Int32 {
    guard let probe = PROBES.first(where: { $0.name == fn }) else { throw ParityError("no function \(fn) (see --list)") }
    guard let bundlePath = o.bundle else { throw ParityError("a job needs --bundle") }
    guard let zone = TimeZone(identifier: o.zone) else { throw ParityError("no zone \(o.zone)") }
    let oracle = try JSOracle(bundle: try String(contentsOfFile: bundlePath, encoding: .utf8))
    let jsZone = try oracle.zone()
    if probe.zoned, jsZone != o.zone {
        throw ParityError("the context reads its clock in \(jsZone), not \(o.zone): start the job with TZ=\(o.zone)")
    }
    let bench = try Bench(oracle: oracle, zone: zone, fixtures: fixturesFolder(try findRepo(o.repo)))
    var r = Rand(seed: seed(o.seed, fn, o.zone))
    var diffs = 0
    let t0 = Date()
    for i in 0..<o.cases {
        let c = try probe.make(&r, bench)
        if !Value.same(c.swift, c.js) {
            diffs += 1
            if diffs <= 10 {
                write("diff " + Value.object(["fn": .string(fn), "zone": .string(o.zone), "case": .n(i), "input": c.input,
                                              "swift": c.swift, "js": c.js]).description)
            }
        }
    }
    write("done " + Value.object(["fn": .string(fn), "zone": .string(o.zone), "cases": .n(o.cases), "diffs": .n(diffs),
                                  "seconds": .number((Date().timeIntervalSince(t0) * 10).rounded() / 10)]).description)
    return diffs == 0 ? 0 : 1
}

// MARK: - The run: every job, in processes of their own

struct Job {
    let probe: Probe
    let zone: String
}

final class Outcomes: @unchecked Sendable {
    private let lock = NSLock()
    private var byJob: [Int: (done: Value?, diffs: [Value], other: [String], status: Int32)] = [:]

    func set(_ i: Int, _ v: (done: Value?, diffs: [Value], other: [String], status: Int32)) {
        lock.lock(); byJob[i] = v; lock.unlock()
    }
    func get(_ i: Int) -> (done: Value?, diffs: [Value], other: [String], status: Int32)? {
        lock.lock(); defer { lock.unlock() }
        return byJob[i]
    }
}

func makeBundle(_ repo: URL) throws -> (path: String, header: String) {
    let out = FileManager.default.temporaryDirectory.appendingPathComponent("stillburn-parity-\(getpid()).js")
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    p.arguments = ["node", repo.appendingPathComponent("ios/tools/parity/bundle.mjs").path, "--repo", repo.path, "--out", out.path]
    try p.run()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw ParityError("bundle.mjs failed (status \(p.terminationStatus))") }
    guard let text = try? String(contentsOf: out, encoding: .utf8) else { throw ParityError("bundle.mjs wrote no bundle") }
    let header = text.prefix { $0 != "\n" }
    return (out.path, String(header.dropFirst(3)))
}

func runAll(_ o: Options) throws -> Int32 {
    let repo = try findRepo(o.repo)
    let probes = PROBES.filter { o.only?.contains($0.name) ?? true }
    if let only = o.only, let unknown = only.subtracting(PROBES.map(\.name)).first {
        throw ParityError("no function \(unknown) (see --list)")
    }
    let (bundlePath, header) = try makeBundle(repo)
    defer { try? FileManager.default.removeItem(atPath: bundlePath) }
    guard let me = Bundle.main.executableURL else { throw ParityError("cannot find this executable") }

    let jobs = probes.flatMap { p in p.zoned ? ZONES.map { Job(probe: p, zone: $0) } : [Job(probe: p, zone: "UTC")] }
        .enumerated().sorted { ($0.element.probe.weight, -$0.offset) > ($1.element.probe.weight, -$1.offset) }.map(\.element)
    write(header)
    write("seed \(o.seed), \(o.cases) cases a function (in each of \(ZONES.count) zones for the clock), \(jobs.count) jobs, "
          + "\(ProcessInfo.processInfo.activeProcessorCount) at a time")

    let outcomes = Outcomes()
    let t0 = Date()
    DispatchQueue.concurrentPerform(iterations: jobs.count) { i in
        let job = jobs[i]
        let p = Process()
        p.executableURL = me
        p.arguments = ["--worker", job.probe.name, "--zone", job.zone, "--cases", String(o.cases), "--seed", String(o.seed),
                       "--bundle", bundlePath, "--repo", repo.path]
        var env = ProcessInfo.processInfo.environment
        env["TZ"] = job.zone
        p.environment = env
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        var done: Value?, diffs: [Value] = [], other: [String] = []
        do {
            try p.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
                if line.hasPrefix("done "), let v = try? JSONDecoder().decode(Value.self, from: Data(line.dropFirst(5).utf8)) { done = v }
                else if line.hasPrefix("diff "), let v = try? JSONDecoder().decode(Value.self, from: Data(line.dropFirst(5).utf8)) {
                    diffs.append(v)
                } else { other.append(String(line)) }
            }
            outcomes.set(i, (done, diffs, other, p.terminationStatus))
        } catch {
            outcomes.set(i, (nil, [], ["could not start: \(error)"], -1))
        }
    }

    // The report, function by function, in PROBES order.
    var total = 0, totalDiffs = 0, failed = 0
    for probe in probes {
        let mine = jobs.indices.filter { jobs[$0].probe.name == probe.name }
        var cases = 0, nDiffs = 0, slowest = 0.0, shown: [Value] = [], problems: [String] = []
        for i in mine {
            guard let out = outcomes.get(i) else { problems.append("\(jobs[i].zone): no result"); continue }
            if let d = out.done, case .number(let c) = d["cases"], case .number(let n) = d["diffs"], case .number(let s) = d["seconds"] {
                cases += Int(c); nDiffs += Int(n); slowest = max(slowest, s)
            } else {
                problems.append("\(jobs[i].zone): status \(out.status): " + out.other.suffix(6).joined(separator: " | "))
            }
            shown += out.diffs
        }
        total += cases; totalDiffs += nDiffs; failed += problems.count
        let place = probe.zoned ? "in \(ZONES.count) zones" : ""
        write("\(probe.name.padding(toLength: 13, withPad: " ", startingAt: 0)) \(String(cases).leftPad(8)) cases \(place.padding(toLength: 12, withPad: " ", startingAt: 0)) "
              + "\(String(nDiffs).leftPad(6)) differences   \(String(format: "%.1f", slowest)) s")
        for d in shown.prefix(10) {
            write("    \(d["zone"].string ?? "") case \(d["case"]): \(d["input"])\n      swift \(d["swift"])\n      js    \(d["js"])")
        }
        for p in problems { write("    FAILED \(p)") }
    }
    write("total: \(total) cases, \(totalDiffs) differences, \(failed) failed jobs, \(String(format: "%.0f", Date().timeIntervalSince(t0))) s")
    return totalDiffs == 0 && failed == 0 ? 0 : 1
}

extension String {
    func leftPad(_ n: Int) -> String { String(repeating: " ", count: max(0, n - count)) + self }
}

// MARK: - Start

do {
    let o = try Options(Array(CommandLine.arguments.dropFirst()))
    if o.list {
        for p in PROBES { write(p.name + (p.zoned ? "  (in each of the \(ZONES.count) zones)" : "")) }
        exit(0)
    }
    if let fn = o.worker { exit(try runJob(o, fn: fn)) }
    exit(try runAll(o))
} catch {
    fail("\(error)")
}
