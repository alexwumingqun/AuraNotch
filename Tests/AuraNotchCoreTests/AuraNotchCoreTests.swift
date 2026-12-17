import XCTest
import AppKit
import Compression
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
        XCTAssertEqual(builtIn.compactHeight, 37, accuracy: 0.1)
        XCTAssertEqual(builtIn.compactWidth, 192 + (86 * 2), accuracy: 0.1)
        XCTAssertEqual(builtIn.expandedWidth, 640, accuracy: 0.1)
        XCTAssertEqual(builtIn.expandedHeight, 316, accuracy: 0.1)

        // Built-in with song text hidden and large height offset: compactHeight stays bounded to menu bar
        let compactNarrow = ScreenNotchGeometry(
            screenWidth: 1512,
            screenHeight: 982,
            safeAreaTop: 32,
            leftAuxiliaryWidth: 663,
            rightAuxiliaryWidth: 664,
            systemStatusBarThickness: 22,
            userWidthOffset: 0,
            userHeightOffset: 100,
            hideSongTextInCompact: true
        )
        XCTAssertEqual(compactNarrow.compactWidth, 185 + (56 * 2), accuracy: 0.1)
        XCTAssertEqual(compactNarrow.compactHeight, 44, accuracy: 0.1)
        XCTAssertEqual(compactNarrow.expandedHeight, 416, accuracy: 0.1)

        // Built-in with centered lyrics strip: adds 20pt under camera notch while keeping slim 64pt wings
        let builtInLyricsStrip = ScreenNotchGeometry(
            screenWidth: 1512,
            screenHeight: 982,
            safeAreaTop: 32,
            leftAuxiliaryWidth: 663,
            rightAuxiliaryWidth: 664,
            systemStatusBarThickness: 22,
            userWidthOffset: 0,
            userHeightOffset: 0,
            hideSongTextInCompact: false,
            showCenteredLyricsStrip: true
        )
        XCTAssertEqual(builtInLyricsStrip.compactHeight, 32 + 20, accuracy: 0.1)
        XCTAssertEqual(builtInLyricsStrip.compactWidth, 185 + (64 * 2), accuracy: 0.1)

        // External non-notch monitor with centered lyrics: zero extra height (lyrics sit in center of top bar)
        let externalLyrics = ScreenNotchGeometry(
            screenWidth: 1920,
            screenHeight: 1080,
            safeAreaTop: 0,
            leftAuxiliaryWidth: nil,
            rightAuxiliaryWidth: nil,
            systemStatusBarThickness: 24,
            userWidthOffset: 0,
            userHeightOffset: 0,
            hideSongTextInCompact: false,
            showCenteredLyricsStrip: true
        )
        XCTAssertEqual(externalLyrics.compactHeight, 24, accuracy: 0.1)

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
        XCTAssertGreaterThanOrEqual(clampedGeometry.compactWidth, 200)
        XCTAssertGreaterThanOrEqual(clampedGeometry.compactHeight, 22)
        XCTAssertGreaterThanOrEqual(clampedGeometry.expandedWidth, 540)
        XCTAssertGreaterThanOrEqual(clampedGeometry.expandedHeight, 230)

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

        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false, urlBridgeToken: "test-secret")
        XCTAssertTrue(store.handleURLCommand(progressURL))
        XCTAssertEqual(store.activeLiveTask?.id, "codex")
        XCTAssertEqual(store.activeLiveTask?.progress ?? -1, 0.65, accuracy: 0.001)

        // Clear progress by id
        let clearURL = try XCTUnwrap(URL(string: "auranotch://clear-progress?id=codex"))
        XCTAssertTrue(store.handleURLCommand(clearURL))
        XCTAssertNil(store.activeLiveTask)

        // Unauthenticated pomodoro URL must be rejected when urlBridgeToken is set
        let unauthPomoURL = try XCTUnwrap(URL(string: "auranotch://pomodoro?action=start&minutes=30&task=Review%20PR%204"))
        XCTAssertFalse(store.handleURLCommand(unauthPomoURL))
        XCTAssertFalse(store.isPomodoroRunning)

        // Authenticated pomodoro URL with valid token succeeds
        let pomoURL = try XCTUnwrap(URL(string: "auranotch://pomodoro?action=start&minutes=30&task=Review%20PR%204&token=test-secret"))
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

    func testCorruptedStateJSONBackupAndSchemaBackwardCompatibility() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("AuraNotchBackupTest_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // 1. Corrupted JSON must be backed up instead of silently discarded
        let corruptedURL = tempDir.appendingPathComponent("state.json")
        try Data("{ invalid json !!!".utf8).write(to: corruptedURL)
        _ = AuraNotchStore(customStorageURL: corruptedURL, startTimers: false)
        let files = try FileManager.default.contentsOfDirectory(atPath: tempDir.path)
        XCTAssertTrue(files.contains(where: { $0.contains("corrupted") }), "Corrupted state JSON must be backed up")

        // 2. Partial JSON with unknown enum values & out-of-range numbers must decode safely and clamp
        let partialJSON = """
        {
          "settings": {
            "morphology": "futureUnknownShape",
            "enabledCockpitWidgets": ["weatherForecast", "removedLegacyWidget"],
            "collapseDebounceMs": 99999,
            "bedtimeHour": 42
          },
          "pomodoroConfig": {
            "focusMinutes": -10,
            "shortBreakMinutes": 500
          }
        }
        """
        let partialURL = tempDir.appendingPathComponent("partial.json")
        try Data(partialJSON.utf8).write(to: partialURL)

        let store = AuraNotchStore(customStorageURL: partialURL, startTimers: false)
        XCTAssertEqual(store.settings.morphology, .classicNotch)
        XCTAssertEqual(store.settings.enabledCockpitWidgets, [.weatherForecast])
        XCTAssertEqual(store.settings.collapseDebounceMs, 2000)
        XCTAssertEqual(store.settings.bedtimeHour, 23)
        XCTAssertEqual(store.pomodoroConfig.focusMinutes, 1)
        XCTAssertEqual(store.pomodoroConfig.shortBreakMinutes, 60)
    }

    func testKeychainMigrationPreservesDiskSecretWhenWriteFails() throws {
        struct FailingSecretStore: SecretStorage {
            func readSecret(account: String) -> String? { nil }
            func writeSecret(_ value: String, account: String) -> Bool { false }
            func deleteSecret(account: String) -> Bool { false }
        }

        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_fail_keychain_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let legacySecret = "sk-must-not-be-lost-123"
        let json = """
        {"settings":{"aiAPIKey":"\(legacySecret)","weatherCity":"上海"}}
        """
        try Data(json.utf8).write(to: tempURL)

        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false, secretStore: FailingSecretStore())
        XCTAssertEqual(store.settings.aiAPIKey, legacySecret)
        let onDisk = try String(contentsOf: tempURL, encoding: .utf8)
        XCTAssertTrue(onDisk.contains(legacySecret), "Legacy key must remain on disk if Keychain write fails")
    }

    func testURLBridgeSecurityTokenAndPayloadLengthClamping() throws {
        // 1. Overlong title & NaN percent clamping
        let longTitle = String(repeating: "A", count: 300)
        let url = try XCTUnwrap(URL(string: "auranotch://progress?id=t1&title=\(longTitle)&percent=nan"))
        let cmd = try XCTUnwrap(NotchURLCommandParser.parse(url))
        guard case .progress(let task) = cmd else {
            return XCTFail("Expected .progress")
        }
        XCTAssertEqual(task.title.count, NotchURLCommandParser.maxTitleLength)
        XCTAssertNil(task.progress)

        // 2. Ask command without valid bridge token must populate draft instead of auto-spending API quota
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_token_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false, urlBridgeToken: "secret-bridge-token")
        let initialMsgCount = store.aiMessages.count
        let untrustedAsk = try XCTUnwrap(URL(string: "auranotch://ask?prompt=Injected%20Prompt"))
        XCTAssertTrue(store.handleURLCommand(untrustedAsk))
        XCTAssertEqual(store.pendingAIDraftPrompt, "Injected Prompt")
        XCTAssertEqual(store.aiMessages.count, initialMsgCount)
        XCTAssertFalse(store.isAIGenerating)
    }

    func testAIAssistantURLValidationReasoningContentAndProposalIdempotency() throws {
        // 1. URL scheme validation
        XCTAssertNotNil(AIAssistantService.validatedCompletionsURL(from: "https://api.deepseek.com/v1"))
        XCTAssertNotNil(AIAssistantService.validatedCompletionsURL(from: "http://localhost:11434/v1"))
        XCTAssertNotNil(AIAssistantService.validatedCompletionsURL(from: "http://127.0.0.1:8080/v1"))
        XCTAssertNil(AIAssistantService.validatedCompletionsURL(from: "http://evil.example.com/v1"))
        XCTAssertNil(AIAssistantService.validatedCompletionsURL(from: "file:///etc/passwd"))

        // 2. DeepSeek-R1 reasoning_content SSE delta support
        XCTAssertEqual(
            AIAssistantService.parseSSEDeltaLine("data: {\"choices\":[{\"delta\":{\"reasoning_content\":\"Thinking...\"}}]}"),
            "Thinking..."
        )

        // 3. Approving the same proposal twice must be idempotent
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_idemp_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false)
        let msgId = try XCTUnwrap(store.aiMessages.first(where: { $0.agentActionProposal != nil })?.id)
        store.approveAgentProposal(messageId: msgId)
        let afterFirstApprove = store.todos.count
        store.approveAgentProposal(messageId: msgId)
        XCTAssertEqual(store.todos.count, afterFirstApprove)
    }

    func testWeatherRollingHourlyForecastDSTProgressAndShiftHotkeyExclusion() throws {
        // 1. Weather rolling hourly forecast relative to referenceDate (14:00 -> 17:00, 20:00, 23:00)
        var times: [String] = []
        var temps: [Double] = []
        var codes: [Int] = []
        for h in 0..<24 {
            times.append(String(format: "2026-06-01T%02d:00", h))
            temps.append(20.0 + Double(h) * 0.5)
            codes.append(0)
        }
        let payload: [String: Any] = [
            "current": ["temperature_2m": 25.0, "relative_humidity_2m": 50, "weather_code": 0, "wind_speed_10m": 8.0],
            "daily": ["temperature_2m_max": [30.0], "temperature_2m_min": [18.0]],
            "hourly": ["time": times, "temperature_2m": temps, "weather_code": codes]
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(secondsFromGMT: 0)!
        let refDate = try XCTUnwrap(utcCal.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: 14, minute: 0)))
        let snap = try XCTUnwrap(WeatherService.parseOpenMeteoJSON(data: data, cityName: "上海", referenceDate: refDate, calendar: utcCal))
        XCTAssertEqual(snap.hourlyForecast.map(\.hourLabel), ["现在", "17:00", "20:00", "23:00"])

        // 2. DST 23-hour spring-forward day progress accuracy (America/Los_Angeles 2026-03-08)
        var laCal = Calendar(identifier: .gregorian)
        laCal.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let dstMidday = try XCTUnwrap(laCal.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 12, minute: 30)))
        let startOfDstDay = laCal.startOfDay(for: dstMidday)
        // Elapsed is 11.5h out of 23h -> exactly 50%
        XCTAssertEqual(dstMidday.timeIntervalSince(startOfDstDay), 11.5 * 3600, accuracy: 1.0)
        let dstProgress = TimeProgressCalculator.progress(for: .timeProgressDay, at: dstMidday, calendar: laCal)
        XCTAssertEqual(dstProgress.fraction, 0.5, accuracy: 0.001)

        // 3. HotkeyMatcher excludes Shift modifier
        XCTAssertFalse(HotkeyMatcher.matchesOption1(keyCode: 18, hasOption: true, hasCommand: false, hasControl: false, hasShift: true, charactersIgnoringModifiers: "1"))
        XCTAssertFalse(HotkeyMatcher.matchesOptionTilde(keyCode: 50, hasOption: true, hasCommand: false, hasControl: false, hasShift: true, charactersIgnoringModifiers: "~"))
    }

    func testDidaTickTickParsingMergeOAuthAndKeychainIsolation() throws {
        // 1. Priority & Date round-trip mapping
        XCTAssertEqual(DidaTickTickSyncService.priorityFromDida(5), .urgent)
        XCTAssertEqual(DidaTickTickSyncService.priorityFromDida(3), .high)
        XCTAssertEqual(DidaTickTickSyncService.priorityFromDida(1), .medium)
        XCTAssertEqual(DidaTickTickSyncService.priorityFromDida(0), .low)
        XCTAssertEqual(DidaTickTickSyncService.didaPriority(from: .urgent), 5)
        XCTAssertNotNil(DidaTickTickSyncService.parseDidaDate("2026-12-14T10:30:00.000+0000"))
        XCTAssertNotNil(DidaTickTickSyncService.parseDidaDate("2026-12-14T10:30:00Z"))

        // 2. Parse project data JSON (skips status == 2 completed tasks)
        let projectJSON = """
        {
          "tasks": [
            {"id": "t1", "projectId": "p1", "title": "提交周报", "content": "含数据复盘", "priority": 5, "status": 0, "dueDate": "2026-12-15T08:00:00+0000"},
            {"id": "t2", "projectId": "p1", "title": "已完成任务", "priority": 1, "status": 2}
          ]
        }
        """
        let parsed = DidaTickTickSyncService.parseProjectDataJSON(
            data: Data(projectJSON.utf8),
            fallbackProjectId: "p1",
            projectName: "工作清单"
        )
        XCTAssertEqual(parsed.count, 1)
        XCTAssertEqual(parsed[0].title, "提交周报")
        XCTAssertEqual(parsed[0].priority, .urgent)
        XCTAssertEqual(parsed[0].categoryTag, "工作清单")
        XCTAssertTrue(parsed[0].isFromDida)

        // 3. Merge preserves local todos, local pomodoro counts & inProgress state, and removes stale remote tasks
        let localOnly = TodoItem(title: "纯本地灵感")
        let existingDida = TodoItem(
            title: "旧标题",
            status: .inProgress,
            completedPomodoros: 3,
            externalSource: .dida365,
            externalTaskId: "t1",
            externalProjectId: "p1"
        )
        let staleDida = TodoItem(
            title: "远端已删除",
            externalSource: .dida365,
            externalTaskId: "t_deleted",
            externalProjectId: "p1"
        )
        let completedDidaToday = TodoItem(
            title: "今天刚完成的滴答任务",
            status: .completed,
            completedAt: Date(),
            externalSource: .dida365,
            externalTaskId: "t_done_today",
            externalProjectId: "p1"
        )
        let merged = DidaTickTickSyncService.mergeRemoteTasks(parsed, into: [existingDida, staleDida, completedDidaToday, localOnly])
        XCTAssertEqual(merged.count, 3)
        let updatedDida = try XCTUnwrap(merged.first(where: { $0.externalTaskId == "t1" }))
        XCTAssertEqual(updatedDida.id, existingDida.id)
        XCTAssertEqual(updatedDida.title, "提交周报")
        XCTAssertEqual(updatedDida.completedPomodoros, 3)
        XCTAssertEqual(updatedDida.status, .inProgress)
        XCTAssertTrue(merged.contains(where: { $0.id == localOnly.id }))
        XCTAssertTrue(merged.contains(where: { $0.externalTaskId == "t_done_today" && $0.status == .completed }))

        // 3b. Recurring task completed today must stay completed during same-day sync even if remote still lists it as status=0
        let recurringCompletedToday = TodoItem(
            title: "每日打卡",
            status: .completed,
            completedAt: Date(),
            externalSource: .dida365,
            externalTaskId: "t1",
            externalProjectId: "p1"
        )
        let mergedRecurring = DidaTickTickSyncService.mergeRemoteTasks(parsed, into: [recurringCompletedToday])
        XCTAssertEqual(mergedRecurring.first?.status, .completed)

        // 4. OAuth authorize URL, loopback HTTP request line & callback URL parsing
        let authURL = try XCTUnwrap(
            DidaTickTickSyncService.buildOAuthAuthorizeURL(region: .china, clientId: "cid_123", state: "st_abc")
        )
        XCTAssertTrue(authURL.absoluteString.hasPrefix("https://dida365.com/oauth/authorize"))
        XCTAssertTrue(authURL.absoluteString.contains("127.0.0.1"))
        let httpParsed = try XCTUnwrap(
            DidaOAuthLoopbackServer.parseHTTPRequestLine("GET /callback?code=loop_code_777&state=st_abc HTTP/1.1\r\nHost: 127.0.0.1:18765\r\n\r\n")
        )
        XCTAssertEqual(httpParsed.code, "loop_code_777")
        XCTAssertEqual(httpParsed.state, "st_abc")
        let callbackURL = try XCTUnwrap(URL(string: "auranotch://oauth/dida?code=auth_code_999&state=st_abc"))
        XCTAssertEqual(NotchURLCommandParser.parse(callbackURL), .didaOAuthCallback(code: "auth_code_999", state: "st_abc"))

        // 5. Dida secrets stay exclusively in SecretStorage and config persists to disk
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_dida_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        let secretStore = InMemorySecretStore()
        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false, secretStore: secretStore)
        store.settings.didaSync.enabled = true
        store.settings.didaSync.region = .international
        store.settings.didaSync.syncIntervalMinutes = 10
        store.didaAccessToken = "dida_super_secret_token_xyz"
        store.didaClientSecret = "dida_client_secret_abc"
        store.saveStateToDisk(immediate: true)

        let diskJSON = try String(contentsOf: tempURL, encoding: .utf8)
        XCTAssertFalse(diskJSON.contains("dida_super_secret_token_xyz"))
        XCTAssertFalse(diskJSON.contains("dida_client_secret_abc"))
        XCTAssertEqual(secretStore.readSecret(account: AuraNotchSecretAccount.didaAccessToken), "dida_super_secret_token_xyz")

        let reloaded = AuraNotchStore(customStorageURL: tempURL, startTimers: false, secretStore: secretStore)
        XCTAssertTrue(reloaded.settings.didaSync.enabled)
        XCTAssertEqual(reloaded.settings.didaSync.region, .international)
        XCTAssertEqual(reloaded.settings.didaSync.syncIntervalMinutes, 10)
        XCTAssertEqual(reloaded.didaAccessToken, "dida_super_secret_token_xyz")
        XCTAssertEqual(reloaded.didaClientSecret, "dida_client_secret_abc")
    }

    func testOpenCodeJSONStreamParsingAndConfigPersistence() throws {
        // 1. Parse step_start, text, and error NDJSON lines
        let stepStart = """
        {"type":"step_start","sessionID":"ses_test_001","part":{"type":"step-start"}}
        """
        let textEvent = """
        {"type":"text","sessionID":"ses_test_001","part":{"type":"text","text":"Hello from OpenCode"}}
        """
        let errEvent = """
        {"type":"error","sessionID":"ses_test_001","error":{"message":"Model unavailable"}}
        """

        let parsedStart = try XCTUnwrap(AIAssistantService.parseOpenCodeJSONLine(stepStart))
        XCTAssertEqual(parsedStart.sessionId, "ses_test_001")
        XCTAssertNil(parsedStart.textDelta)

        let parsedText = try XCTUnwrap(AIAssistantService.parseOpenCodeJSONLine(textEvent))
        XCTAssertEqual(parsedText.sessionId, "ses_test_001")
        XCTAssertEqual(parsedText.textDelta, "Hello from OpenCode")

        let parsedErr = try XCTUnwrap(AIAssistantService.parseOpenCodeJSONLine(errEvent))
        XCTAssertEqual(parsedErr.errorMessage, "Model unavailable")

        XCTAssertNil(AIAssistantService.parseOpenCodeJSONLine("plain log line"))

        // 2. OpenCodeConfig persistence & model preset selection
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_opencode_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false)
        store.settings.selectedAIModel = .openCodeCLI
        store.settings.openCode.modelOverride = "anthropic/claude-sonnet-4"
        store.settings.openCode.autoApprove = true
        store.saveStateToDisk(immediate: true)

        let reloaded = AuraNotchStore(customStorageURL: tempURL, startTimers: false)
        XCTAssertEqual(reloaded.settings.selectedAIModel, .openCodeCLI)
        XCTAssertEqual(reloaded.settings.openCode.modelOverride, "anthropic/claude-sonnet-4")
        XCTAssertTrue(reloaded.settings.openCode.autoApprove)

        // 3. Parse `opencode models` output (deduplicated, skips log/blank/URL lines)
        let rawModels = """
        opencode/claude-sonnet-5-5
        amd/DeepSeek-V4.1-Flash
        opencode/claude-sonnet-5-5
        https://ignored.example.com/model
        some warning line with spaces
        opencode/gpt-5.5
        """
        let parsedModels = AIAssistantService.parseOpenCodeModelsOutput(rawModels)
        XCTAssertEqual(parsedModels, ["opencode/claude-sonnet-5-5", "amd/DeepSeek-V4.1-Flash", "opencode/gpt-5.5"])
    }

    func testClipboardHistoryBluetoothSymbolsAndWeComICSMeetingParsing() throws {
        // 1. Clipboard history deduplication, pinning, clear-unpinned & persistence
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_clip_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false)
        store.recordClipboardText("First snippet")
        store.recordClipboardText("Second snippet")
        store.recordClipboardText("First snippet") // deduplicate and move to top
        XCTAssertEqual(store.clipboardHistory.count, 2)
        XCTAssertEqual(store.clipboardHistory.first?.text, "First snippet")

        let pinnedId = try XCTUnwrap(store.clipboardHistory.first?.id)
        store.togglePinClipboardItem(pinnedId)
        store.clearClipboardHistory()
        XCTAssertEqual(store.clipboardHistory.count, 1)
        XCTAssertEqual(store.clipboardHistory.first?.id, pinnedId)

        // Sensitive credentials must never be recorded, and long text must be capped
        store.recordClipboardText("AccessKey ID: LTAI0000111122223333\nAccessKey Secret: fakeSecretExample12345")
        store.recordClipboardText("oc_sk_exampletoken_1234567890abcdef")
        store.recordClipboardText("Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9")
        XCTAssertEqual(store.clipboardHistory.count, 1)
        store.recordClipboardText(String(repeating: "x", count: 3000))
        XCTAssertEqual(store.clipboardHistory.count, 2)
        XCTAssertEqual(store.clipboardHistory.last?.text.count, AuraNotchStore.maxClipboardEntryLength)

        // 2. Bluetooth device symbol inference
        XCTAssertEqual(BluetoothDeviceEvent.inferSymbol(for: "AirPods Pro 2"), "airpodspro")
        XCTAssertEqual(BluetoothDeviceEvent.inferSymbol(for: "Magic Keyboard"), "keyboard")
        XCTAssertEqual(BluetoothDeviceEvent.inferSymbol(for: "MX Master 3S Mouse"), "computermouse")

        // 3. WeCom ICS parsing with folded lines & meeting URL extraction
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = try XCTUnwrap(utc.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 9, minute: 0)))
        let ics = """
        BEGIN:VCALENDAR
        BEGIN:VEVENT
        UID:wecom-001
        SUMMARY:架构评审\\, Q4复盘
        DTSTART:20261215T093000Z
        DTEND:20261215T103000Z
        DESCRIPTION:请点击加入企业微信会议 https://meeting.tencent.com/dm/
         abc123456 准时参会
        END:VEVENT
        BEGIN:VEVENT
        UID:wecom-past
        SUMMARY:已结束会议
        DTSTART:20261215T070000Z
        DTEND:20261215T080000Z
        END:VEVENT
        END:VCALENDAR
        """
        let events = CalendarMeetingService.parseICSEvents(ics, now: now, sourceName: "企业微信")
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].title, "架构评审, Q4复盘")
        XCTAssertEqual(events[0].meetingURL, "https://meeting.tencent.com/dm/abc123456")
        XCTAssertEqual(events[0].minutesUntilStart(from: now), 30)
    }

    func testUpdateCheckServiceSemVerComparisonAndGitHubReleaseParsing() throws {
        // 1. SemVer comparison edge cases
        XCTAssertTrue(UpdateCheckService.isNewerVersion("v1.2.0", than: "1.1.0"))
        XCTAssertTrue(UpdateCheckService.isNewerVersion("1.2.1", than: "1.2"))
        XCTAssertTrue(UpdateCheckService.isNewerVersion("2.0.0", than: "1.9.9"))
        XCTAssertTrue(UpdateCheckService.isNewerVersion("1.2.0", than: "1.2.0-beta.1"))
        XCTAssertFalse(UpdateCheckService.isNewerVersion("v1.2.0", than: "1.2.0"))
        XCTAssertFalse(UpdateCheckService.isNewerVersion("1.1.9", than: "1.2.0"))
        XCTAssertFalse(UpdateCheckService.isNewerVersion("1.2.0-beta.1", than: "1.2.0"))
        XCTAssertFalse(UpdateCheckService.isNewerVersion("not-a-version", than: "1.2.0"))

        // 2. Valid GitHub Release JSON parsing with DMG asset extraction
        let validJSON = """
        {
          "tag_name": "v1.3.0",
          "name": "AuraNotch v1.3.0",
          "draft": false,
          "prerelease": false,
          "html_url": "https://github.com/wushaonan/AuraNotch/releases/tag/v1.3.0",
          "published_at": "2026-12-20T08:00:00Z",
          "body": "Highlights: native update notifications and more.",
          "assets": [
            {
              "name": "AuraNotch-v1.3.0-macOS.zip",
              "browser_download_url": "https://github.com/wushaonan/AuraNotch/releases/download/v1.3.0/AuraNotch-v1.3.0-macOS.zip"
            },
            {
              "name": "AuraNotch-v1.3.0.dmg",
              "browser_download_url": "https://github.com/wushaonan/AuraNotch/releases/download/v1.3.0/AuraNotch-v1.3.0.dmg"
            }
          ]
        }
        """
        let parsed = try XCTUnwrap(UpdateCheckService.parseGitHubReleaseJSON(Data(validJSON.utf8)))
        XCTAssertEqual(parsed.tagName, "v1.3.0")
        XCTAssertEqual(parsed.version, "1.3.0")
        XCTAssertEqual(parsed.dmgDownloadURL?.lastPathComponent, "AuraNotch-v1.3.0.dmg")

        // 3. Reject prerelease, draft, and non-GitHub URLs
        let prereleaseJSON = """
        {"tag_name":"v1.4.0-rc1","draft":false,"prerelease":true,"html_url":"https://github.com/wushaonan/AuraNotch/releases/tag/v1.4.0-rc1"}
        """
        XCTAssertNil(UpdateCheckService.parseGitHubReleaseJSON(Data(prereleaseJSON.utf8)))

        let untrustedHostJSON = """
        {"tag_name":"v9.9.9","draft":false,"prerelease":false,"html_url":"https://evil.example.com/releases/v9.9.9"}
        """
        XCTAssertNil(UpdateCheckService.parseGitHubReleaseJSON(Data(untrustedHostJSON.utf8)))
    }

    func testAuraL10nLanguageResolutionAndPersistence() throws {
        defer { AuraL10n.setLanguage(.system) }

        XCTAssertTrue(AuraL10n.resolvedIsEnglish(for: .english, preferredLanguages: ["zh-Hans-CN"]))
        XCTAssertFalse(AuraL10n.resolvedIsEnglish(for: .simplifiedChinese, preferredLanguages: ["en-US"]))
        XCTAssertTrue(AuraL10n.resolvedIsEnglish(for: .system, preferredLanguages: ["en-US"]))
        XCTAssertFalse(AuraL10n.resolvedIsEnglish(for: .system, preferredLanguages: ["zh-Hans-CN"]))

        AuraL10n.setLanguage(.english)
        XCTAssertEqual(NotchTab.cockpit.title, "Cockpit")
        XCTAssertEqual(PomodoroPhase.focus.title, "Focus")

        AuraL10n.setLanguage(.simplifiedChinese)
        XCTAssertEqual(NotchTab.cockpit.title, "灵动方舱")
        XCTAssertEqual(PomodoroPhase.focus.title, "深度专注")

        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("auranotch_lang_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        let store = AuraNotchStore(customStorageURL: tempURL, startTimers: false)
        store.settings.appLanguage = .english
        store.saveStateToDisk(immediate: true)

        let reloaded = AuraNotchStore(customStorageURL: tempURL, startTimers: false)
        XCTAssertEqual(reloaded.settings.appLanguage, .english)
    }

    func testSodaMusicKRCLyricsQueueCacheAndEntriesExtraction() throws {
        // 1. KRC millisecond karaoke lines must parse cleanly into synced LyricLine items
        let krc = """
        [38896,4287]<0,164,0>漫<164,163,0>长<600,164,0>旅<764,163,0>途
        [43456,4599]<0,164,0>破<164,163,0>碎<300,164,0>的<500,163,0>梦
        """
        let parsed = LRCParser.parse(krc)
        XCTAssertEqual(parsed.count, 2)
        XCTAssertEqual(parsed[0].timeSeconds, 38.896, accuracy: 0.001)
        XCTAssertEqual(parsed[0].text, "漫长旅途")
        XCTAssertEqual(parsed[1].timeSeconds, 43.456, accuracy: 0.001)
        XCTAssertEqual(parsed[1].text, "破碎的梦")

        // 2. Prefixed gzip QueueCache payload extraction
        let queueJSON = """
        {"u_1:feed":{"savedAt":1797419088609,"lastPlayedKey":"track-7614687285402372148","playables":[{"key":"track-7614687285402372148","track":{"id":"7614687285402372148","name":"旧梦沉夜","duration":135040,"artists":[{"name":"听风听雨听己"}],"album":{"name":"旧梦沉夜"},"colors":{"playing_wave_color":{"rgb":"b17a4e"}}}}]}}
        """
        let srcBytes = Array(queueJSON.utf8)
        var deflateBuf = [UInt8](repeating: 0, count: srcBytes.count + 256)
        let encodedCount = srcBytes.withUnsafeBufferPointer { s in
            deflateBuf.withUnsafeMutableBufferPointer { d in
                compression_encode_buffer(d.baseAddress!, d.count, s.baseAddress!, s.count, nil, COMPRESSION_ZLIB)
            }
        }
        XCTAssertGreaterThan(encodedCount, 0)
        var wrapped = Data([0x01, 0x00, 0x00, 0x00]) // 4-byte LunaStorage prefix
        wrapped.append(contentsOf: [0x1F, 0x8B, 0x08, 0x00, 0, 0, 0, 0, 0, 0xFF]) // RFC 1952 gzip header
        wrapped.append(contentsOf: deflateBuf[0..<encodedCount])
        var isizeLE = UInt32(srcBytes.count).littleEndian
        wrapped.append(contentsOf: [0, 0, 0, 0]) // CRC32 placeholder (unused by Compression inflate)
        withUnsafeBytes(of: &isizeLE) { wrapped.append(contentsOf: $0) }

        let snapshot = try XCTUnwrap(SodaMusicLocalReader.parseQueueCache(data: wrapped))
        XCTAssertEqual(snapshot.trackId, "7614687285402372148")
        XCTAssertEqual(snapshot.title, "旧梦沉夜")
        XCTAssertEqual(snapshot.artist, "听风听雨听己")
        XCTAssertEqual(snapshot.durationSeconds, 135.04, accuracy: 0.01)
        XCTAssertEqual(snapshot.accentHex, "#b17a4e")

        // 3. MessagePack-encoded synced lyrics extraction from entries.db format
        let krcBytes = Array(krc.utf8)
        var entriesBlob = Data("prefix_7614687285402372148_meta_hide_request_lyrics_type_translation_contributor".utf8)
        entriesBlob.append(0xDA) // str16
        entriesBlob.append(UInt8((krcBytes.count >> 8) & 0xFF))
        entriesBlob.append(UInt8(krcBytes.count & 0xFF))
        entriesBlob.append(contentsOf: krcBytes)
        entriesBlob.append(contentsOf: Data("trailing_binary_garbage".utf8))

        let extracted = try XCTUnwrap(SodaMusicLocalReader.extractSyncedLyrics(trackId: "7614687285402372148", from: entriesBlob))
        XCTAssertEqual(extracted, krc)

        // 4. Wall-clock playback progression stays drift-free and only emits when the active lyric line index changes
        let svc = MusicNowPlayingService()
        svc.selectPreset(.midnightRain, autoPlay: true)
        let t0 = Date(timeIntervalSince1970: 1_760_000_000)
        svc.anchorPlaybackClock(elapsed: 0.0, at: t0)
        // First query at t0+1.2s emits line 0; second query at t0+3.5s (still line 0) returns nil
        XCTAssertNotNil(svc.advanceWallClockIfLyricLineChanged(now: t0.addingTimeInterval(1.2)))
        XCTAssertNil(svc.advanceWallClockIfLyricLineChanged(now: t0.addingTimeInterval(3.5)))
        // At t0+6.2s (crosses 6.0s line boundary) emits updated track with exact wall-clock elapsed
        let advanced = try XCTUnwrap(svc.advanceWallClockIfLyricLineChanged(now: t0.addingTimeInterval(6.2)))
        XCTAssertEqual(advanced.elapsedSeconds, 6.2, accuracy: 0.01)

        // 5. Soda Music Accessibility bottom-bar clock parser
        let mmss = try XCTUnwrap(SodaMusicLocalReader.parsePlayerBarTimeText("01:05 / 03:48"))
        XCTAssertEqual(mmss.elapsedSeconds, 65.0, accuracy: 0.01)
        XCTAssertEqual(mmss.durationSeconds, 228.0, accuracy: 0.01)
        let hhmmss = try XCTUnwrap(SodaMusicLocalReader.parsePlayerBarTimeText("1:02:05 / 1:10:00"))
        XCTAssertEqual(hhmmss.elapsedSeconds, 3725.0, accuracy: 0.01)
        XCTAssertEqual(hhmmss.durationSeconds, 4200.0, accuracy: 0.01)
        XCTAssertNil(SodaMusicLocalReader.parsePlayerBarTimeText("05:00 / 03:00"))
        XCTAssertNil(SodaMusicLocalReader.parsePlayerBarTimeText("https://example.com/800:800.jpg"))
    }

    func testAuditP0RegressionsDidaRecurringDuplicateIdICSValarmAndCalendarToday() throws {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let yesterday = try XCTUnwrap(utc.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 10)))
        let today = try XCTUnwrap(utc.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 10)))
        let nextMonth = try XCTUnwrap(utc.date(from: DateComponents(year: 2027, month: 1, day: 15, hour: 10)))

        // 1. Duplicate externalTaskId in localTodos must NEVER crash mergeRemoteTasks,
        //    and a recurring Dida task completed yesterday whose remote dueDate moved to next month must stay completed!
        let dup1 = TodoItem(
            title: "每月还白条",
            status: .completed,
            dueDate: yesterday,
            completedAt: yesterday,
            externalSource: .dida365,
            externalTaskId: "rec-1",
            externalProjectId: "proj-1"
        )
        let dup2 = TodoItem(
            title: "每月还白条",
            status: .backlog,
            dueDate: yesterday,
            externalSource: .dida365,
            externalTaskId: "rec-1",
            externalProjectId: "proj-1"
        )
        let failedProjectTodo = TodoItem(
            title: "网络波动清单里的任务",
            status: .inProgress,
            dueDate: today,
            externalSource: .dida365,
            externalTaskId: "fail-1",
            externalProjectId: "proj-failed"
        )
        let remoteNextCycle = TodoItem(
            title: "每月还白条",
            status: .backlog,
            dueDate: nextMonth,
            externalSource: .dida365,
            externalTaskId: "rec-1",
            externalProjectId: "proj-1"
        )
        let merged = DidaTickTickSyncService.mergeRemoteTasks(
            [remoteNextCycle],
            into: [dup1, dup2, failedProjectTodo],
            failedProjectIds: ["proj-failed"],
            now: today,
            calendar: utc
        )
        XCTAssertEqual(merged.count, 2)
        let recMerged = try XCTUnwrap(merged.first { $0.externalTaskId == "rec-1" })
        XCTAssertEqual(recMerged.status, .completed, "Recurring task due in future month must stay completed across midnight")
        XCTAssertTrue(merged.contains { $0.externalTaskId == "fail-1" && $0.status == .inProgress }, "Failed project tasks must be preserved")

        // 2. ICS parser must ignore nested VALARM SUMMARY/DESCRIPTION and respect TZID
        let icsWithValarm = """
        BEGIN:VCALENDAR
        BEGIN:VEVENT
        UID:wecom-valarm-1
        SUMMARY:核心需求评审
        DTSTART;TZID=Asia/Shanghai:20261217T183000
        DTEND;TZID=Asia/Shanghai:20261217T193000
        DESCRIPTION:入会链接 https://meeting.tencent.com/dm/realmeeting
        BEGIN:VALARM
        ACTION:DISPLAY
        SUMMARY:提醒闹钟
        DESCRIPTION:15分钟前提醒
        END:VALARM
        END:VEVENT
        END:VCALENDAR
        """
        let parsedEvents = CalendarMeetingService.parseICSEvents(icsWithValarm, now: today, sourceName: "企业微信")
        XCTAssertEqual(parsedEvents.count, 1)
        XCTAssertEqual(parsedEvents[0].title, "核心需求评审")
        XCTAssertEqual(parsedEvents[0].meetingURL, "https://meeting.tencent.com/dm/realmeeting")
        // 18:30 Asia/Shanghai == 10:30 UTC (30 mins after `today` = 10:00 UTC)
        XCTAssertEqual(parsedEvents[0].minutesUntilStart(from: today), 30)

        // 3. CalendarGridGenerator.isToday must NOT mark another year's referenceDate as today
        let distantMonth = try XCTUnwrap(utc.date(from: DateComponents(year: 2020, month: 1, day: 15)))
        let cells2020 = CalendarGridGenerator.generateCells(for: .month, referenceDate: distantMonth, todos: [], focusMinutesByDayKey: [:], calendar: utc)
        XCTAssertFalse(cells2020.contains(where: \.isToday))

        // 4. Case-insensitive APFS zip staging must succeed for Report.txt + report.txt
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("AuraCaseZip_\(UUID().uuidString)", isDirectory: true)
        let dirA = tmpDir.appendingPathComponent("A", isDirectory: true)
        let dirB = tmpDir.appendingPathComponent("B", isDirectory: true)
        try FileManager.default.createDirectory(at: dirA, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: dirB, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let fA = dirA.appendingPathComponent("Report.txt")
        let fB = dirB.appendingPathComponent("report.txt")
        try Data("A".utf8).write(to: fA)
        try Data("B".utf8).write(to: fB)
        let itemA = try XCTUnwrap(FileShelfService.makeShelfItem(from: fA))
        let itemB = try XCTUnwrap(FileShelfService.makeShelfItem(from: fB))
        let zipOut = FileShelfService.compressItemsToZip([itemA, itemB], outputDirectory: tmpDir)
        XCTAssertNotNil(zipOut)
    }

    func testSelfTemporaryArtifactCleanupPreservesActiveAndThirdPartyFiles() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("AuraCleanupTest_\(UUID().uuidString)", isDirectory: true)
        let archives = root.appendingPathComponent("AuraNotchShelfArchives", isDirectory: true)
        let staging = root.appendingPathComponent("AuraNotchZipStaging_deadbeef", isDirectory: true)
        let support = root.appendingPathComponent("Support", isDirectory: true)
        try fm.createDirectory(at: archives, withIntermediateDirectories: true)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        try fm.createDirectory(at: support, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        let oldArchive = archives.appendingPathComponent("old.zip")
        let activeArchive = archives.appendingPathComponent("active.zip")
        let recentArchive = archives.appendingPathComponent("recent.zip")
        let stagingFile = staging.appendingPathComponent("staged.bin")
        let oldBackup = support.appendingPathComponent("auranotch_state_v1.corrupted_1234.json")
        let thirdPartyFile = root.appendingPathComponent("unrelated_user_file.txt")

        let payload = Data(repeating: 0x42, count: 1024)
        for url in [oldArchive, activeArchive, recentArchive, stagingFile, oldBackup, thirdPartyFile] {
            try payload.write(to: url)
        }

        let now = Date()
        let tenDaysAgo = now.addingTimeInterval(-10 * 86_400)
        for url in [oldArchive, activeArchive, staging, oldBackup] {
            try fm.setAttributes([.modificationDate: tenDaysAgo], ofItemAtPath: url.path)
        }

        // Auto mode (olderThanDays: 7): removes oldArchive, staging, oldBackup; preserves activeArchive, recentArchive, thirdPartyFile
        let autoReport = FileShelfService.cleanupTemporaryArtifacts(
            olderThanDays: 7,
            activeShelfPaths: [activeArchive.path],
            tempDirectory: root,
            appSupportDirectory: support,
            now: now
        )
        XCTAssertEqual(autoReport.removedFileCount, 3)
        XCTAssertGreaterThanOrEqual(autoReport.freedBytes, 3072)
        XCTAssertFalse(fm.fileExists(atPath: oldArchive.path))
        XCTAssertFalse(fm.fileExists(atPath: staging.path))
        XCTAssertFalse(fm.fileExists(atPath: oldBackup.path))
        XCTAssertTrue(fm.fileExists(atPath: activeArchive.path))
        XCTAssertTrue(fm.fileExists(atPath: recentArchive.path))
        XCTAssertTrue(fm.fileExists(atPath: thirdPartyFile.path))

        // Manual mode (olderThanDays: 0): also removes recentArchive while STILL preserving activeArchive & thirdPartyFile
        let manualReport = FileShelfService.cleanupTemporaryArtifacts(
            olderThanDays: 0,
            activeShelfPaths: [activeArchive.path],
            tempDirectory: root,
            appSupportDirectory: support,
            now: now
        )
        XCTAssertEqual(manualReport.removedFileCount, 1)
        XCTAssertFalse(fm.fileExists(atPath: recentArchive.path))
        XCTAssertTrue(fm.fileExists(atPath: activeArchive.path))
        XCTAssertTrue(fm.fileExists(atPath: thirdPartyFile.path))

        XCTAssertGreaterThan(SystemMonitorService.readAvailableDiskGB(), 0.0)
        XCTAssertTrue(QuickActionShortcut.defaultShortcuts.contains { $0.actionKind == .cleanMemoryAndDisk })
    }
}

