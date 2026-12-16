import SwiftUI
import AuraNotchCore

public struct NotchTodoPomodoroTabView: View {
    @ObservedObject public var store: AuraNotchStore
    @State private var newTodoTitle: String = ""
    @State private var newTodoPriority: TodoPriority = .high
    @State private var showEmptyInputAlert: Bool = false
    @FocusState private var isInputFocused: Bool

    public init(store: AuraNotchStore) {
        self.store = store
    }

    public var body: some View {
        HStack(spacing: 12) {
            // Left: Pomodoro Focus Station
            pomodoroPanel
                .frame(width: 235)

            // Right: Todo List with Filter, Sort, Quick Add & Expandable Details
            todoListPanel
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var pomodoroPanel: some View {
        VStack(spacing: 8) {
            // Phase selector pills
            HStack(spacing: 4) {
                ForEach(PomodoroPhase.allCases) { phase in
                    Button {
                        store.resetPomodoro(to: phase)
                    } label: {
                        Text(phase.title)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(store.pomodoroPhase == phase ? .white : .white.opacity(0.6))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(store.pomodoroPhase == phase ? Color(hex: "#F97316") : Color.white.opacity(0.08))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 2)

            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 7)
                    .frame(width: 96, height: 96)
                Circle()
                    .trim(from: 0, to: store.pomodoroProgressFraction)
                    .stroke(
                        AngularGradient(
                            colors: [Color(hex: "#F97316"), Color(hex: "#EC4899"), Color(hex: "#F59E0B")],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 96, height: 96)

                VStack(spacing: 2) {
                    Text(store.formattedPomodoroTime)
                        .font(.system(size: 20, weight: .heavy, design: .monospaced))
                        .foregroundStyle(.white)
                    Text("第 \(store.completedFocusCyclesInStreak + 1)/\(store.pomodoroConfig.cyclesBeforeLongBreak) 轮")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }

            // Linked task selector
            Menu {
                Button("自由专注 (不绑定任务)") {
                    withAnimation {
                        store.unlinkPomodoro()
                    }
                }
                Divider()
                ForEach(store.todos.filter { !$0.isCompleted }) { item in
                    Button(item.title) {
                        withAnimation {
                            store.bindAndStartPomodoro(for: item.id)
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: store.linkedTodoItem != nil ? "flame.fill" : "circle.dashed")
                        .font(.system(size: 9.5))
                        .foregroundStyle(Color(hex: "#F97316"))
                    Text(store.linkedTodoItem?.title ?? "自由专注 (未关联任务)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.white.opacity(0.08)))
            }
            .menuStyle(.borderlessButton)

            HStack(spacing: 8) {
                Button {
                    store.startOrPausePomodoro()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: store.isPomodoroRunning ? "pause.fill" : "play.fill")
                        Text(
                        store.isPomodoroRunning
                            ? AuraL10n.t("暂停专注", en: "Pause")
                            : AuraL10n.t("开始专注", en: "Start Focus")
                    )
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color(hex: "#F97316")))
                }
                .buttonStyle(.plain)

                Button {
                    store.skipPomodoroPhase()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(6)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
                .help("跳过当前阶段")

                Button {
                    store.resetPomodoro()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(6)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
                .help("重置计时")
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.8)
                )
        )
    }

    private var todoListPanel: some View {
        VStack(alignment: .leading, spacing: 7) {
            // Top bar: Filter pills + Sort menu
            HStack(spacing: 5) {
                ForEach(TodoFilterMode.allCases) { mode in
                    Button {
                        store.todoFilter = mode
                    } label: {
                        Text(mode.title)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(store.todoFilter == mode ? .white : .white.opacity(0.6))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(store.todoFilter == mode ? Color(hex: "#38BDF8").opacity(0.32) : Color.white.opacity(0.07))
                            )
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                if store.settings.didaSync.enabled {
                    Button {
                        Task { await store.syncWithDida(manual: true) }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 9, weight: .bold))
                            Text(store.isDidaSyncing ? "同步中" : "滴答")
                                .font(.system(size: 9.5, weight: .semibold))
                        }
                        .foregroundStyle(Color(hex: "#38BDF8"))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color(hex: "#38BDF8").opacity(0.18)))
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isDidaSyncing)
                    .help("立即同步滴答清单待办")
                }

                Menu {
                    ForEach(TodoSortOrder.allCases) { order in
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                store.todoSortOrder = order
                            }
                        } label: {
                            HStack {
                                Text(order.title)
                                if store.todoSortOrder == order {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.up.arrow.down")
                        Text(store.todoSortOrder.title)
                    }
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(Color(hex: "#38BDF8"))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.08)))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            // Quick Add Bar with Visual Empty-State Feedback
            HStack(spacing: 6) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.black.opacity(0.45))
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(
                            showEmptyInputAlert
                            ? Color(hex: "#EF4444")
                            : (isInputFocused ? Color(hex: "#38BDF8") : Color(hex: "#38BDF8").opacity(0.45)),
                            lineWidth: showEmptyInputAlert ? 1.5 : 1
                        )
                        .animation(.easeInOut(duration: 0.18), value: showEmptyInputAlert)

                    TextField(
                        showEmptyInputAlert ? "⚠️ 请先在此输入待办名称，再点添加…" : "快速添加待办事项（回车即刻上岛）…",
                        text: $newTodoTitle
                    )
                    .focused($isInputFocused)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .onChange(of: newTodoTitle) { _, val in
                        if !val.isEmpty { showEmptyInputAlert = false }
                    }
                    .onSubmit {
                        submitNewTodo()
                    }
                }
                .frame(height: 27)

                Menu {
                    ForEach(TodoPriority.allCases) { prio in
                        Button {
                            newTodoPriority = prio
                        } label: {
                            HStack {
                                Text(prio.title)
                                if newTodoPriority == prio {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "tag.fill")
                            .font(.system(size: 8.5))
                        Text(newTodoPriority.title)
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(priorityColor(newTodoPriority))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(priorityColor(newTodoPriority).opacity(0.16)))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(priorityColor(newTodoPriority).opacity(0.4), lineWidth: 0.8))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("设置新建待办事项的优先级（输入内容后点加号或回车添加）")

                Button {
                    submitNewTodo()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 19))
                        .foregroundStyle(
                            newTodoTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? Color(hex: "#38BDF8").opacity(0.65)
                            : Color(hex: "#38BDF8")
                        )
                }
                .buttonStyle(.plain)
                .help("添加到待办清单（支持回车快速添加）")
            }

            // Scrollable Todo Rows with Expandable Details
            ScrollView {
                LazyVStack(spacing: 5) {
                    ForEach(store.filteredAndSortedTodos) { item in
                        todoRowView(item)
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.8)
                )
        )
    }

    private func todoRowView(_ item: TodoItem) -> some View {
        let isLinked = store.linkedTodoId == item.id
        let isFocusingThis = isLinked && store.isPomodoroRunning

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Button {
                    store.toggleTodoCompletion(item.id)
                } label: {
                    Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 14))
                        .foregroundStyle(item.isCompleted ? Color(hex: "#10B981") : priorityColor(item.priority))
                }
                .buttonStyle(.plain)

                Text(item.title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .strikethrough(item.isCompleted, color: .white.opacity(0.5))
                    .foregroundStyle(item.isCompleted ? .white.opacity(0.45) : .white.opacity(0.95))
                    .lineLimit(1)

                Spacer()

                // Linked Pomodoro Active Badge right on the row!
                if isLinked {
                    HStack(spacing: 3) {
                        Image(systemName: isFocusingThis ? "flame.fill" : "pause.circle.fill")
                            .font(.system(size: 9))
                        Text(isFocusingThis ? store.formattedPomodoroTime : "已锁定")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    }
                    .foregroundStyle(Color(hex: "#F97316"))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color(hex: "#F97316").opacity(0.2)))
                    .overlay(Capsule().strokeBorder(Color(hex: "#F97316").opacity(0.7), lineWidth: 0.8))
                }

                Text("🍅\(item.completedPomodoros)/\(item.estimatedPomodoros)")
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))

                if item.isFromDida {
                    Text("滴答")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(Color(hex: "#38BDF8"))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Color(hex: "#38BDF8").opacity(0.18)))
                }

                Text(item.priority.title)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(priorityColor(item.priority))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(priorityColor(item.priority).opacity(0.18)))

                Button {
                    store.toggleTodoExpandedInIsland(item.id)
                } label: {
                    Image(systemName: item.isExpandedInIsland ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .buttonStyle(.plain)
                .help("展开查看任务详情")
            }

            if item.isExpandedInIsland {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        if !item.notes.isEmpty {
                            Text(item.notes)
                                .font(.system(size: 10.5))
                                .foregroundStyle(.white.opacity(0.72))
                        }
                        HStack(spacing: 8) {
                            Label(item.categoryTag, systemImage: "tag.fill")
                            Label(item.status.title, systemImage: "flag.fill")
                        }
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(Color(hex: "#38BDF8"))
                    }
                    Spacer()

                    // Dynamic Focus Action Button with clear interactive feedback
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                            store.togglePomodoroForTodo(todoId: item.id)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            if isFocusingThis {
                                Image(systemName: "pause.fill")
                                    .font(.system(size: 9))
                                Text("专注中 · 暂停")
                            } else if isLinked {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 9))
                                Text("已锁定 · 继续")
                            } else {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 9))
                                Text("绑定并专注")
                            }
                        }
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(
                                isFocusingThis
                                ? LinearGradient(colors: [Color(hex: "#EF4444"), Color(hex: "#F97316")], startPoint: .leading, endPoint: .trailing)
                                : (isLinked
                                    ? LinearGradient(colors: [Color(hex: "#10B981"), Color(hex: "#059669")], startPoint: .leading, endPoint: .trailing)
                                    : LinearGradient(colors: [Color(hex: "#F97316"), Color(hex: "#EA580C")], startPoint: .leading, endPoint: .trailing))
                            )
                        )
                        .overlay(
                            Capsule().strokeBorder(isFocusingThis ? Color.white.opacity(0.5) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .help(isFocusingThis ? "点击暂停当前任务的番茄钟" : (isLinked ? "点击继续专注当前任务" : "锁定此任务并立即启动番茄专注"))

                    if isLinked {
                        Button {
                            withAnimation {
                                store.unlinkPomodoro()
                            }
                        } label: {
                            Text("解绑")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.7))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.white.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                        .help("解除与番茄钟的关联")
                    }

                    Button {
                        store.deleteTodo(item.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 10.5))
                            .foregroundStyle(Color(hex: "#EF4444"))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.leading, 22)
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isFocusingThis ? Color(hex: "#F97316").opacity(0.12) : Color.white.opacity(item.isExpandedInIsland ? 0.09 : 0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(isFocusingThis ? Color(hex: "#F97316").opacity(0.55) : Color.clear, lineWidth: 1)
        )
    }

    private func submitNewTodo() {
        let trimmed = newTodoTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
                showEmptyInputAlert = true
                isInputFocused = true
            }
            return
        }
        store.addTodo(title: trimmed, priority: newTodoPriority)
        newTodoTitle = ""
        showEmptyInputAlert = false
    }

    private func priorityColor(_ priority: TodoPriority) -> Color {
        switch priority {
        case .low: return Color(hex: "#94A3B8")
        case .medium: return Color(hex: "#38BDF8")
        case .high: return Color(hex: "#F59E0B")
        case .urgent: return Color(hex: "#EF4444")
        }
    }
}
