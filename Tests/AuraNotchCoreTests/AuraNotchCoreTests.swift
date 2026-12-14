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
}

