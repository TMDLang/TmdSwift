#if os(macOS)
    import Foundation
    import Testing

    @Test(arguments: [80, 90, 95])
    func coverageSummaryCountsOnlyProjectSourceLines(base: Int) throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let filter = root.appendingPathComponent("scripts/coverage.jq")
        let input = Pipe()
        let output = Pipe()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["jq", "-rs", "--arg", "root", root.path, "-f", filter.path]
        process.currentDirectoryURL = root
        process.standardInput = input
        process.standardOutput = output
        try process.run()
        let fixture = """
            {"data":[{"files":[
              {"filename":"\(root.path)/Sources/A/a.swift","summary":{"lines":{"count":2,"covered":1}}},
              {"filename":"\(root.path)/Sources/B/b.swift","summary":{"lines":{"count":8,"covered":8}}},
              {"filename":"\(root.path)/Tests/t.swift","summary":{"lines":{"count":5,"covered":5}}},
              {"filename":"\(root.path)/.build/checkouts/pkg/Sources/c.swift","summary":{"lines":{"count":9,"covered":0}}}
            ]}]}
            """
        let baseline = """
            {"data":[{"files":[
              {"filename":"\(root.path)/base/Sources/A/a.swift","summary":{"lines":{"count":100,"covered":\(base)}}}
            ]}]}
            """
        input.fileHandleForWriting.write(Data((fixture + "\n" + baseline).utf8))
        input.fileHandleForWriting.closeFile()
        let result = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        #expect(process.terminationStatus == 0)
        let delta = base == 80 ? "+10" : base == 90 ? "0" : "-5"
        #expect(
            String(decoding: result, as: UTF8.self).contains(
                "| \(base)% | 90% (9/10) | \(delta) pp |"))
    }
#endif
