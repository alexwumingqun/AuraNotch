import XCTest
import AppKit
@testable import AuraNotchCore

@MainActor
final class AuraNotchCoreTests: XCTestCase {

    func testScreenNotchGeometryBuiltInVsExternalMonitor() {
        // 1. Built-in MacBook Pro 14" with physical notch (safeAreaTop = 37)
        let builtIn = ScreenNotchGeometry(
            screenWidth: 1512,
            screenHeight: 982,
            safeAreaTop: 37,
            leftAuxiliaryWidth: 660,
            rightAuxiliaryWidth: 660,
            systemStatusBarThickness: 24,
            userWidthOffset: 0,
            userHeightOffset: 0,
            hideSongTextInCompact: false
        )
        XCTAssertTrue(builtIn.hasPhysicalNotch)
        XCTAssertEqual(builtIn.hardwareNotchWidth, 192, accuracy: 0.1)
        XCTAssertEqual(builtIn.compactHeight, 37 + 4, accuracy: 0.1)
        XCTAssertEqual(builtIn.compactWidth, 192 + (128 * 2), accuracy: 0.1)

        // 2. External monitor without physical notch (safeAreaTop = 0, statusBar = 24)
        let external = ScreenNotchGeometry(
            screenWidth: 2560,
            screenHeight: 1440,
            safeAreaTop: 0,
            leftAuxiliaryWidth: nil,
            rightAuxiliaryWidth: nil,
            systemStatusBarThickness: 24,
            userWidthOffset: 0,
            userHeightOffset: 0,
            hideSongTextInCompact: true
        )
        XCTAssertFalse(external.hasPhysicalNotch)
        // Must match menu bar thickness (24pt) so it does not pierce below the external screen menu bar
        XCTAssertEqual(external.compactHeight, 24, accuracy: 0.1)
        XCTAssertLessThan(external.compactWidth, builtIn.compactWidth)
    }

    func testNumberedCalendarGridGenerator() {
        let cal = Calendar(identifier: .gregorian)
        let refDate = Date(timeIntervalSince1970: 1_762_656_000)
        let key = CalendarGridGenerator.dayKey(for: refDate, calendar: cal)
        let todos = [
            TodoItem(title: "Task 1", status: .completed, dueDate: refDate),
            TodoItem(title: "Task 2", status: .backlog, dueDate: refDate)
        ]
        let focusMap = [key: 50]

        let monthCells = CalendarGridGenerator.generateCells(
            for: .month,
            referenceDate: refDate,
            todos: todos,
            focusMinutesByDayKey: focusMap,
            calendar: cal
        )
        XCTAssertFalse(monthCells.isEmpty)
        XCTAssertEqual(monthCells.count % 7, 0)
        // Verify every cell has a valid explicit dayNumber (1...31)
        for cell in monthCells {
            XCTAssertTrue((1...31).contains(cell.dayNumber), "Day number must be 1...31, got \(cell.dayNumber)")
        }

        let targetCell = monthCells.first { $0.id == key }
        XCTAssertNotNil(targetCell)
        XCTAssertEqual(targetCell?.completedTasksCount, 1)
        XCTAssertEqual(targetCell?.totalTasksCount, 2)
        XCTAssertEqual(targetCell?.focusMinutes, 50)
        XCTAssertEqual(targetCell?.checkInIntensity, 3)

        let weekCells = CalendarGridGenerator.generateCells(
            for: .week,
            referenceDate: refDate,
            todos: todos,
            focusMinutesByDayKey: focusMap,
            calendar: cal
        )
        XCTAssertEqual(weekCells.count, 7)
    }

    func testLRCParserExpandsRepeatedLyricsInPlaybackOrder() {
        let lines = LRCParser.parse("""
        [ti:Song]
        [00:10.50][01:02.00] [Chorus] Hello
        [00:25]Verse
        [01:03][01:04]
        """)

        XCTAssertEqual(lines.map(\.timeSeconds), [10.5, 25, 62])
        XCTAssertEqual(lines.map(\.text), ["[Chorus] Hello", "Verse", "[Chorus] Hello"])
    }

    func testLRCParserAndActiveNextLineResolution() {
        let rawLRC = """
        [00:00.00]First line of song
        [00:06.50]Second line of song
        [00:12.00]Third line of song
        """
        let lines = LRCParser.parse(rawLRC)
        XCTAssertEqual(lines.count, 3)
        XCTAssertEqual(lines[0].timeSeconds, 0.0, accuracy: 0.01)
        XCTAssertEqual(lines[1].timeSeconds, 6.5, accuracy: 0.01)
        XCTAssertEqual(lines[2].timeSeconds, 12.0, accuracy: 0.01)

        let atSevenSec = LRCParser.activeAndNextLine(in: lines, at: 7.2, loopDuration: 20.0)
        XCTAssertEqual(atSevenSec.current?.text, "Second line of song")
        XCTAssertEqual(atSevenSec.next?.text, "Third line of song")
        XCTAssertEqual(atSevenSec.index, 1)

        // Wrap-around next line at the end
        let atFifteenSec = LRCParser.activeAndNextLine(in: lines, at: 15.0, loopDuration: 20.0)
        XCTAssertEqual(atFifteenSec.current?.text, "Third line of song")
        XCTAssertEqual(atFifteenSec.next?.text, "First line of song")
    }

    func testFileShelfImageConversionAndZipArchiving() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("AuraNotchTestShelf_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Create a real PNG image
        let imgSize = NSSize(width: 64, height: 64)
        let img = NSImage(size: imgSize)
        img.lockFocus()
        NSColor.systemBlue.setFill()
        NSBezierPath(rect: NSRect(origin: .zero, size: imgSize)).fill()
        img.unlockFocus()

        let pngURL = tempDir.appendingPathComponent("test_icon.png")
        let tiffData = try XCTUnwrap(img.tiffRepresentation)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: tiffData))
        let pngData = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try pngData.write(to: pngURL)

        let shelfItem = try XCTUnwrap(FileShelfService.makeShelfItem(from: pngURL))
        XCTAssertTrue(shelfItem.isImage)
        XCTAssertGreaterThan(shelfItem.fileSizeBytes, 0)

        // Convert to JPEG
        let convertedJPEG = try XCTUnwrap(FileShelfService.convertImageItem(shelfItem, to: .jpegCompressed, outputDirectory: tempDir))
        XCTAssertEqual(convertedJPEG.fileExtension, "jpg")
        XCTAssertTrue(FileManager.default.fileExists(atPath: convertedJPEG.filePath))

        // Compress to ZIP archive
        let zipItem = try XCTUnwrap(FileShelfService.compressItemsToZip([shelfItem, convertedJPEG], outputDirectory: tempDir))
        XCTAssertEqual(zipItem.fileExtension, "zip")
        XCTAssertTrue(FileManager.default.fileExists(atPath: zipItem.filePath))
        XCTAssertGreaterThan(zipItem.fileSizeBytes, 0)
    }

    func testStoreTodoPomodoroAndAgentApprovalPersistence() throws {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_test_store_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false)
        let initialCount = store.todos.count

        store.addTodo(title: "Ship AuraNotch Native App", categoryTag: "Release", priority: .urgent, estimatedPomodoros: 3)
        XCTAssertEqual(store.todos.count, initialCount + 1)

        let addedTodo = try XCTUnwrap(store.todos.first)
        store.linkedTodoId = addedTodo.id

        // Simulate completing a Pomodoro focus session
        store.pomodoroConfig = PomodoroConfiguration(focusMinutes: 1, shortBreakMinutes: 1, longBreakMinutes: 5, cyclesBeforeLongBreak: 2)
        store.resetPomodoro(to: .focus)
        store.isPomodoroRunning = true
        store.pomodoroRemainingSeconds = 1
        store.tickPomodoroOneSecond()

        // Should have transitioned to shortBreak, recorded 1 session, and incremented linkedTodo.completedPomodoros
        XCTAssertEqual(store.pomodoroPhase, .shortBreak)
        XCTAssertEqual(store.completedFocusCyclesInStreak, 1)
        let updatedTodo = try XCTUnwrap(store.todos.first { $0.id == addedTodo.id })
        XCTAssertEqual(updatedTodo.completedPomodoros, 1)
        XCTAssertEqual(updatedTodo.status, .inProgress)

        // Test AI Agent proposal approval
        if let firstMsgId = store.aiMessages.first?.id {
            let beforeTodos = store.todos.count
            store.approveAgentProposal(messageId: firstMsgId)
            XCTAssertGreaterThan(store.todos.count, beforeTodos)
        }

        // Reload store from disk and verify persistence
        let reloadedStore = AuraNotchStore(customStorageURL: tempURL, startTimers: false)
        XCTAssertEqual(reloadedStore.todos.count, store.todos.count)
    }

    func testEdgeCasesEmptyInputsAndClampingBoundaries() {
        // 1. Extreme negative offsets in ScreenNotchGeometry must clamp safely
        let clampedGeometry = ScreenNotchGeometry(
            screenWidth: 1440,
            screenHeight: 900,
            safeAreaTop: 0,
            leftAuxiliaryWidth: nil,
            rightAuxiliaryWidth: nil,
            systemStatusBarThickness: 24,
            userWidthOffset: -999,
            userHeightOffset: -999,
            hideSongTextInCompact: true
        )
        XCTAssertGreaterThanOrEqual(clampedGeometry.compactWidth, 240)
        XCTAssertGreaterThanOrEqual(clampedGeometry.compactHeight, 22)
        XCTAssertGreaterThanOrEqual(clampedGeometry.expandedWidth, 560)
        XCTAssertGreaterThanOrEqual(clampedGeometry.expandedHeight, 200)

        // 2. Empty, metadata-only, and untimed fallback LRC input
        XCTAssertTrue(LRCParser.parse("   \n  ").isEmpty)
        XCTAssertTrue(LRCParser.parse("[ti:Song Title]\n[ar:Artist]\n[invalid]text\n[00:05.00]   ").isEmpty)
        let untimedFallback = LRCParser.parse("Untimed line one\nUntimed line two")
        XCTAssertEqual(untimedFallback.count, 2)
        XCTAssertEqual(untimedFallback[0].timeSeconds, 0.0, accuracy: 0.01)
        XCTAssertEqual(untimedFallback[1].timeSeconds, 5.0, accuracy: 0.01)
        let emptyLookup = LRCParser.activeAndNextLine(in: [], at: 10.0)
        XCTAssertNil(emptyLookup.current)
        XCTAssertNil(emptyLookup.next)
        XCTAssertEqual(emptyLookup.index, 0)

        // 3. Empty FileShelf operations
        let tempDir = FileManager.default.temporaryDirectory
        XCTAssertNil(FileShelfService.compressItemsToZip([], outputDirectory: tempDir))
        let missingURL = tempDir.appendingPathComponent("non_existent_\(UUID().uuidString).png")
        XCTAssertNil(FileShelfService.makeShelfItem(from: missingURL))

        // 4. TimeProgressCalculator boundaries
        let now = Date()
        let dayProg = TimeProgressCalculator.progress(for: .timeProgressDay, at: now)
        let weekProg = TimeProgressCalculator.progress(for: .timeProgressWeek, at: now)
        let yearProg = TimeProgressCalculator.progress(for: .timeProgressYear, at: now)
        XCTAssertTrue((0.0...1.0).contains(dayProg.fraction))
        XCTAssertTrue((0.0...1.0).contains(weekProg.fraction))
        XCTAssertTrue((0.0...1.0).contains(yearProg.fraction))
        XCTAssertTrue(dayProg.label.hasPrefix("日 "))
        XCTAssertTrue(weekProg.label.hasPrefix("周 "))
        XCTAssertTrue(yearProg.label.hasPrefix("年 "))
    }

    func testEdgeCasesBlankTodoLongBreakAndAgentProposalRejection() throws {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_edge_store_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false)
        let startTodoCount = store.todos.count

        // Whitespace-only Todo should be ignored
        store.addTodo(title: "   \n\t  ")
        XCTAssertEqual(store.todos.count, startTodoCount)

        // Pomodoro Long Break after 2 focus cycles
        store.pomodoroConfig = PomodoroConfiguration(
            focusMinutes: 1,
            shortBreakMinutes: 1,
            longBreakMinutes: 15,
            cyclesBeforeLongBreak: 2,
            autoStartNextPhase: false,
            playSoundOnCompletion: false
        )
        store.completedFocusCyclesInStreak = 1
        store.resetPomodoro(to: .focus)
        store.isPomodoroRunning = true
        store.pomodoroRemainingSeconds = 1
        store.tickPomodoroOneSecond()

        // 2nd cycle completed -> should enter .longBreak and pause since autoStartNextPhase == false
        XCTAssertEqual(store.pomodoroPhase, .longBreak)
        XCTAssertFalse(store.isPomodoroRunning)
        XCTAssertEqual(store.pomodoroRemainingSeconds, 15 * 60)

        // Rejecting an AI Agent proposal must mark isApproved = false without adding Todos
        if let firstMsgId = store.aiMessages.first(where: { $0.agentActionProposal != nil })?.id {
            store.rejectAgentProposal(messageId: firstMsgId)
            let updatedMsg = try XCTUnwrap(store.aiMessages.first { $0.id == firstMsgId })
            XCTAssertEqual(updatedMsg.agentActionProposal?.isApproved, false)
            XCTAssertEqual(store.todos.count, startTodoCount)
        }
    }

    func testHotkeyMatcherDirectoryShelfAndWeatherCityPreservation() throws {
        // 1. HotkeyMatcher layout-independent matching for Option+1 and Option+~
        XCTAssertTrue(HotkeyMatcher.matchesOption1(keyCode: 18, hasOption: true, hasCommand: false, hasControl: false, charactersIgnoringModifiers: "¡"))
        XCTAssertFalse(HotkeyMatcher.matchesOption1(keyCode: 18, hasOption: true, hasCommand: true, hasControl: false, charactersIgnoringModifiers: "1"))
        XCTAssertTrue(HotkeyMatcher.matchesOptionTilde(keyCode: 50, hasOption: true, hasCommand: false, hasControl: false, charactersIgnoringModifiers: "`"))
        XCTAssertFalse(HotkeyMatcher.matchesOptionTilde(keyCode: 50, hasOption: false, hasCommand: false, hasControl: false, charactersIgnoringModifiers: "`"))

        // 2. Directory Shelf sizing & duplicate filename ZIP deduplication
        let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent("TestDirShelf_\(UUID().uuidString)", isDirectory: true)
        let subA = tempRoot.appendingPathComponent("subA", isDirectory: true)
        let subB = tempRoot.appendingPathComponent("subB", isDirectory: true)
        try FileManager.default.createDirectory(at: subA, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: subB, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let fileA = subA.appendingPathComponent("notes.txt")
        let fileB = subB.appendingPathComponent("notes.txt")
        try Data("Hello A".utf8).write(to: fileA)
        try Data("Hello B longer".utf8).write(to: fileB)

        let dirItem = try XCTUnwrap(FileShelfService.makeShelfItem(from: subA))
        XCTAssertTrue(dirItem.isDirectory)
        XCTAssertFalse(dirItem.isImage)
        XCTAssertGreaterThan(dirItem.fileSizeBytes, 0)

        let itemA = try XCTUnwrap(FileShelfService.makeShelfItem(from: fileA))
        let itemB = try XCTUnwrap(FileShelfService.makeShelfItem(from: fileB))
        let zipDupes = try XCTUnwrap(FileShelfService.compressItemsToZip([itemA, itemB], outputDirectory: tempRoot))
        XCTAssertTrue(FileManager.default.fileExists(atPath: zipDupes.filePath))

        // 3. WeatherService custom city name preservation
        let resolved = WeatherService.resolvePresetOrCleanedCity("拉萨")
        XCTAssertEqual(resolved.displayName, "拉萨")
        XCTAssertNil(resolved.coordinate)
    }

    func testAPIKeyStoredInSecretStoreNeverWrittenToDiskJSONAndMigratesLegacy() throws {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_secret_test_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let secretStore = InMemorySecretStore()
        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false, secretStore: secretStore)
        let secretValue = "sk-test-keychain-987654321"
        store.settings.aiAPIKey = secretValue
        store.saveStateToDisk(immediate: true)

        // 1. Secret must be saved in secretStore and NEVER appear in disk JSON
        XCTAssertEqual(secretStore.readSecret(account: AuraNotchSecretAccount.aiAPIKey), secretValue)
        let jsonString = try String(contentsOf: tempURL, encoding: .utf8)
        XCTAssertFalse(jsonString.contains(secretValue), "Plaintext API key must never be written to JSON on disk")

        // 2. Reloading must hydrate the API key back from secretStore
        let reloaded = AuraNotchStore(customStorageURL: tempURL, startTimers: false, secretStore: secretStore)
        XCTAssertEqual(reloaded.settings.aiAPIKey, secretValue)

        // 3. Legacy JSON containing plaintext aiAPIKey must auto-migrate to secretStore and scrub disk JSON
        let legacyURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_legacy_secret_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: legacyURL) }

        let legacySecret = "sk-legacy-plaintext-456789"
        let injectedJSON = jsonString.replacingOccurrences(
            of: "\"weatherCity\"",
            with: "\"aiAPIKey\":\"\(legacySecret)\",\"weatherCity\""
        )
        try Data(injectedJSON.utf8).write(to: legacyURL)

        let freshSecretStore = InMemorySecretStore()
        let migrated = AuraNotchStore(customStorageURL: legacyURL, startTimers: false, secretStore: freshSecretStore)
        XCTAssertEqual(migrated.settings.aiAPIKey, legacySecret)
        XCTAssertEqual(freshSecretStore.readSecret(account: AuraNotchSecretAccount.aiAPIKey), legacySecret)
        let scrubbedJSON = try String(contentsOf: legacyURL, encoding: .utf8)
        XCTAssertFalse(scrubbedJSON.contains(legacySecret), "Legacy plaintext API key must be scrubbed after Keychain migration")
    }

    func testAIAssistantMultimodalVisionPayloadAndMultiTurnHistory() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("AuraNotchVisionTest_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let imgURL = tempDir.appendingPathComponent("sample.png")
        let rep = try XCTUnwrap(
            NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: 32,
                pixelsHigh: 32,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        )
        let pngData = try XCTUnwrap(rep.representation(using: .png, properties: [:]))
        try pngData.write(to: imgURL)

        let history = [
            AIChatMessage(role: .user, content: "Earlier question", modelBadge: "You"),
            AIChatMessage(role: .assistant, content: "Earlier answer", modelBadge: "DeepSeek-V3")
        ]

        let payload = AIAssistantService.buildRequestPayload(
            prompt: "Describe this UI screenshot",
            attachedImagePaths: [imgURL.path],
            history: history,
            modelIdentifier: "gpt-4o",
            stream: true
        )

        XCTAssertEqual(payload["model"] as? String, "gpt-4o")
        XCTAssertEqual(payload["stream"] as? Bool, true)

        let messages = try XCTUnwrap(payload["messages"] as? [[String: Any]])
        // system + 2 history + 1 current user = 4 messages
        XCTAssertEqual(messages.count, 4)
        XCTAssertEqual(messages[0]["role"] as? String, "system")
        XCTAssertEqual(messages[1]["content"] as? String, "Earlier question")
        XCTAssertEqual(messages[2]["content"] as? String, "Earlier answer")

        let userContent = try XCTUnwrap(messages[3]["content"] as? [[String: Any]])
        XCTAssertEqual(userContent.count, 2)
        XCTAssertEqual(userContent[0]["type"] as? String, "text")
        XCTAssertEqual(userContent[0]["text"] as? String, "Describe this UI screenshot")
        XCTAssertEqual(userContent[1]["type"] as? String, "image_url")
        let imageObj = try XCTUnwrap(userContent[1]["image_url"] as? [String: String])
        let dataURL = try XCTUnwrap(imageObj["url"])
        XCTAssertTrue(dataURL.hasPrefix("data:image/jpeg;base64,"))
        XCTAssertGreaterThan(dataURL.count, 64)
    }

    func testAIAssistantSSEDeltaParsingAndStructuredAgentProposals() throws {
        // 1. SSE delta line parsing
        XCTAssertEqual(
            AIAssistantService.parseSSEDeltaLine("data: {\"choices\":[{\"delta\":{\"content\":\"Hello \"}}]}"),
            "Hello "
        )
        XCTAssertNil(AIAssistantService.parseSSEDeltaLine("data: [DONE]"))
        XCTAssertNil(AIAssistantService.parseSSEDeltaLine("data: {\"choices\":[{\"delta\":{}}]}"))
        XCTAssertNil(AIAssistantService.parseSSEDeltaLine(": keepalive"))

        // 2. Structured model-emitted agent proposal extraction
        let rawModelReply = """
        Here is your release plan:
        1. Ship Keychain storage
        2. Enable SSE streaming

        ```auranotch-action
        {"actionType":"createTodos","title":"Add 2 release tasks","payloadText":"1. Ship Keychain storage\\n2. Enable SSE streaming"}
        ```
        """
        let extracted = AIAssistantService.extractAgentProposal(from: rawModelReply)
        XCTAssertFalse(extracted.cleanedContent.contains("auranotch-action"))
        XCTAssertTrue(extracted.cleanedContent.contains("Ship Keychain storage"))
        let proposal = try XCTUnwrap(extracted.proposal)
        XCTAssertEqual(proposal.actionType, .createTodos)
        XCTAssertEqual(proposal.title, "Add 2 release tasks")

        // 3. Ordinary reply without fence must NOT synthesize fake proposals
        let ordinary = AIAssistantService.extractAgentProposal(from: "Sure, let's discuss your todo architecture and pomodoro theory.")
        XCTAssertNil(ordinary.proposal)

        // 4. Streaming preview hides in-progress action fence
        let partial = "Done planning!\n```auranotch-action\n{\"actionType\":\"crea"
        XCTAssertEqual(AIAssistantService.visibleStreamingText(from: partial), "Done planning!")
    }

    func testAIAssistantUnconfiguredKeyReturnsHonestGuidance() async {
        let service = AIAssistantService()
        let reply = await service.generateReply(
            prompt: "帮我翻译这段话并拆解待办计划",
            attachedImagePaths: [],
            model: .deepSeekV3,
            customBaseURL: "",
            customModelName: "",
            apiKey: ""
        )
        XCTAssertNil(reply.agentActionProposal)
        XCTAssertTrue(reply.content.contains("Keychain"))
        XCTAssertTrue(reply.modelBadge.contains("未配置"))
    }

    func testLiveActivityURLCommandParserAndStoreExecution() throws {
        // 1. Parse progress command with percent clamping
        let progressURL = try XCTUnwrap(URL(string: "auranotch://progress?id=codex&title=Codex%20Refactor&subtitle=Running%20tests&percent=65&state=running"))
        let parsedProgress = try XCTUnwrap(NotchURLCommandParser.parse(progressURL))
        guard case .progress(let task) = parsedProgress else {
            return XCTFail("Expected .progress command")
        }
        XCTAssertEqual(task.id, "codex")
        XCTAssertEqual(task.title, "Codex Refactor")
        XCTAssertEqual(task.subtitle, "Running tests")
        XCTAssertEqual(task.progress ?? -1, 0.65, accuracy: 0.001)
        XCTAssertEqual(task.state, .running)

        // 2. Reject wrong scheme or missing title
        XCTAssertNil(NotchURLCommandParser.parse(try XCTUnwrap(URL(string: "https://example.com/notify?title=Hi"))))
        XCTAssertNil(NotchURLCommandParser.parse(try XCTUnwrap(URL(string: "auranotch://notify?subtitle=NoTitle"))))

        // 3. Execute URL commands directly against AuraNotchStore
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_url_test_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false)
        XCTAssertTrue(store.handleURLCommand(progressURL))
        XCTAssertEqual(store.activeLiveTask?.id, "codex")
        XCTAssertEqual(store.activeLiveTask?.progress ?? -1, 0.65, accuracy: 0.001)

        // Clear progress by id
        let clearURL = try XCTUnwrap(URL(string: "auranotch://clear-progress?id=codex"))
        XCTAssertTrue(store.handleURLCommand(clearURL))
        XCTAssertNil(store.activeLiveTask)

        // Start pomodoro with custom duration & task via URL
        let pomoURL = try XCTUnwrap(URL(string: "auranotch://pomodoro?action=start&minutes=30&task=Review%20PR%204"))
        XCTAssertTrue(store.handleURLCommand(pomoURL))
        XCTAssertTrue(store.isPomodoroRunning)
        XCTAssertEqual(store.pomodoroConfig.focusMinutes, 30)
        XCTAssertEqual(store.todos.first?.title, "Review PR 4")
    }

    func testNotchMotionStateSmoothingAndIdleStability() {
        let motion = NotchMotionState()
        XCTAssertEqual(motion.audioSpectrumBars, NotchMotionState.idleSpectrumBars)

        // Real synth bars blend smoothly into bounds
        let realBars = [0.9, 0.8, 0.7, 0.6, 0.5, 0.4, 0.3, 0.2]
        motion.tickSpectrum(isPlaying: true, realSynthBars: realBars)
        XCTAssertNotEqual(motion.audioSpectrumBars, NotchMotionState.idleSpectrumBars)
        for v in motion.audioSpectrumBars {
            XCTAssertTrue((0.14...0.98).contains(v))
        }

        // Stopping playback returns cleanly to idle bars
        motion.tickSpectrum(isPlaying: false, realSynthBars: nil)
        XCTAssertEqual(motion.audioSpectrumBars, NotchMotionState.idleSpectrumBars)

        // Pet movement bounces cleanly between boundaries
        motion.petHorizontalOffset = 51.0
        motion.petMovingRight = true
        motion.tickPet(enabled: true)
        XCTAssertFalse(motion.petMovingRight)
    }
}

