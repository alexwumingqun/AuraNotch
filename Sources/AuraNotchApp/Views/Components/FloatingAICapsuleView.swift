import SwiftUI
import AuraNotchCore

public struct FloatingAICapsuleView: View {
    @ObservedObject public var store: AuraNotchStore
    @State private var queryText: String = ""

    public init(store: AuraNotchStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#38BDF8"), Color(hex: "#A855F7")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 28, height: 28)
                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                }

                TextField("向 \(store.settings.selectedAIModel.displayName) 提问、拆解待办或总结文本…", text: $queryText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(.white)
                    .onSubmit {
                        submitQuery()
                    }

                Menu {
                    ForEach(AIModelPreset.allCases) { model in
                        Button(model.displayName) {
                            store.settings.selectedAIModel = model
                        }
                    }
                } label: {
                    Text(store.settings.selectedAIModel.displayName)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Color(hex: store.settings.selectedAIModel.badgeColorHex))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.10))
                        )
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Button {
                    submitQuery()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(Color(hex: "#38BDF8"))
                }
                .buttonStyle(.plain)

                Button {
                    store.isFloatingAICapsuleVisible = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
            }

            if let latestReply = store.aiMessages.last(where: { $0.role == .assistant }) {
                Divider().background(Color.white.opacity(0.12))
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(latestReply.modelBadge)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color(hex: "#38BDF8"))
                        Spacer()
                        Button("在刘海岛内展开完整会话 →") {
                            store.activeNotchTab = .aiChat
                            store.expandIsland()
                            store.isFloatingAICapsuleVisible = false
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                    }
                    Text(.init(latestReply.content))
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(4)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            ZStack {
                VisualEffectBlurView(material: .hudWindow, blendingMode: .behindWindow)
                Color.black.opacity(0.84)
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color(hex: "#38BDF8").opacity(0.6), Color(hex: "#A855F7").opacity(0.4)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.2
                    )
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        )
        .shadow(color: .black.opacity(0.45), radius: 18, x: 0, y: 8)
    }

    private func submitQuery() {
        let trimmed = queryText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.sendAIMessage(trimmed)
        queryText = ""
    }
}
