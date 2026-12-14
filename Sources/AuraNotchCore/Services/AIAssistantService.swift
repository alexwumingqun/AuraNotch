import Foundation
import AppKit

public struct AIAssistantService: Sendable {
    public static let actionFenceLanguage = "auranotch-action"

    private static let systemPrompt = """
    You are AuraNotch, a concise, structured macOS productivity assistant living inside the MacBook Notch.
    Respond in the same language as the user (Chinese or English).

    When—and ONLY when—the user explicitly asks to break down tasks into todos, save a summary to their scratchpad/notes, or start a Pomodoro focus timer, append a single fenced JSON block at the very end of your response using the exact language tag `auranotch-action`:
    ```auranotch-action
    {"actionType":"createTodos","title":"Add 3 tasks to Todo board","payloadText":"1. First task\\n2. Second task\\n3. Third task"}
    ```
    Valid `actionType` values:
    - `"createTodos"`: `payloadText` contains newline-separated actionable todo items tailored to the user's request.
    - `"appendQuickNote"`: `payloadText` contains the concise note text to append to the scratchpad.
    - `"startPomodoro"`: `payloadText` contains the focus duration in minutes as an integer string (e.g. `"25"`).
    Never output an `auranotch-action` block for ordinary questions.
    """

    public init() {}

    /// Resizes and JPEG-encodes a local image file into a standard OpenAI Vision `data:image/jpeg;base64,...` URI.
    public static func encodeImageAsDataURL(
        atPath path: String,
        maxDimension: CGFloat = 1280,
        compressionFactor: CGFloat = 0.78
    ) -> String? {
        guard FileManager.default.fileExists(atPath: path),
              let imageData = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let sourceRep = NSBitmapImageRep(data: imageData) else {
            return nil
        }

        let srcW = CGFloat(sourceRep.pixelsWide)
        let srcH = CGFloat(sourceRep.pixelsHigh)
        guard srcW > 0, srcH > 0 else { return nil }

        let scale = min(1.0, maxDimension / max(srcW, srcH))
        let targetW = max(1, Int((srcW * scale).rounded()))
        let targetH = max(1, Int((srcH * scale).rounded()))

        let outputRep: NSBitmapImageRep
        if scale < 1.0,
           let resizedRep = NSBitmapImageRep(
               bitmapDataPlanes: nil,
               pixelsWide: targetW,
               pixelsHigh: targetH,
               bitsPerSample: 8,
               samplesPerPixel: 4,
               hasAlpha: true,
               isPlanar: false,
               colorSpaceName: .deviceRGB,
               bytesPerRow: 0,
               bitsPerPixel: 0
           ),
           let context = NSGraphicsContext(bitmapImageRep: resizedRep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            context.imageInterpolation = .high
            sourceRep.draw(in: NSRect(x: 0, y: 0, width: targetW, height: targetH))
            NSGraphicsContext.restoreGraphicsState()
            outputRep = resizedRep
        } else {
            outputRep = sourceRep
        }

        guard let jpegData = outputRep.representation(
            using: .jpeg,
            properties: [.compressionFactor: compressionFactor]
        ) else {
            return nil
        }

        return "data:image/jpeg;base64,\(jpegData.base64EncodedString())"
    }

    /// Builds an OpenAI-compatible Chat Completions request body with multi-turn context,
    /// genuine base64 Vision `image_url` blocks, and SSE streaming flag.
    public static func buildRequestPayload(
        prompt: String,
        attachedImagePaths: [String],
        history: [AIChatMessage],
        modelIdentifier: String,
        stream: Bool = true,
        maxHistoryMessages: Int = 10
    ) -> [String: Any] {
        var messages: [[String: Any]] = [
            ["role": "system", "content": systemPrompt]
        ]

        let recentHistory = history
            .filter { ($0.role == .user || $0.role == .assistant) && !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .suffix(maxHistoryMessages)

        for msg in recentHistory {
            messages.append([
                "role": msg.role.rawValue,
                "content": msg.content
            ])
        }

        let encodedImages = attachedImagePaths.compactMap { encodeImageAsDataURL(atPath: $0) }
        if !encodedImages.isEmpty {
            var contentParts: [[String: Any]] = [
                ["type": "text", "text": prompt]
            ]
            for dataURL in encodedImages {
                contentParts.append([
                    "type": "image_url",
                    "image_url": ["url": dataURL]
                ])
            }
            messages.append([
                "role": "user",
                "content": contentParts
            ])
        } else {
            messages.append([
                "role": "user",
                "content": prompt
            ])
        }

        return [
            "model": modelIdentifier,
            "messages": messages,
            "temperature": 0.7,
            "stream": stream
        ]
    }

    /// Parses a single Server-Sent Events (`data: ...`) line and extracts the incremental text delta.
    public static func parseSSEDeltaLine(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("data:") else { return nil }
        let payload = trimmed.dropFirst(5).trimmingCharacters(in: .whitespaces)
        guard !payload.isEmpty, payload != "[DONE]",
              let data = payload.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let first = choices.first,
              let delta = first["delta"] as? [String: Any],
              let content = delta["content"] as? String,
              !content.isEmpty else {
            return nil
        }
        return content
    }

    /// Extracts a model-emitted structured ```auranotch-action``` proposal block,
    /// stripping the raw JSON fence from the user-visible message text.
    public static func extractAgentProposal(from rawReply: String) -> (cleanedContent: String, proposal: AIAgentActionProposal?) {
        let pattern = #"```auranotch-action\s*\n([\s\S]*?)\n```"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []),
              let match = regex.firstMatch(in: rawReply, options: [], range: NSRange(rawReply.startIndex..., in: rawReply)),
              let fullRange = Range(match.range, in: rawReply),
              let jsonRange = Range(match.range(at: 1), in: rawReply) else {
            return (rawReply.trimmingCharacters(in: .whitespacesAndNewlines), nil)
        }

        let jsonString = String(rawReply[jsonRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        var cleaned = rawReply
        cleaned.removeSubrange(fullRange)
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let data = jsonString.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawType = obj["actionType"] as? String,
              let payloadText = obj["payloadText"] as? String,
              !payloadText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return (cleaned, nil)
        }

        let actionType: AIAgentActionProposal.AgentActionType?
        switch rawType.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "createTodos", AIAgentActionProposal.AgentActionType.createTodos.rawValue:
            actionType = .createTodos
        case "appendQuickNote", AIAgentActionProposal.AgentActionType.appendQuickNote.rawValue:
            actionType = .appendQuickNote
        case "startPomodoro", AIAgentActionProposal.AgentActionType.startPomodoro.rawValue:
            actionType = .startPomodoro
        default:
            actionType = nil
        }

        guard let resolvedType = actionType else {
            return (cleaned, nil)
        }

        let defaultTitle: String
        switch resolvedType {
        case .createTodos: defaultTitle = "AI Agent 提议：写入待办清单"
        case .appendQuickNote: defaultTitle = "AI Agent 提议：保存到临时速记"
        case .startPomodoro: defaultTitle = "AI Agent 提议：启动专注番茄钟"
        }
        let title = (obj["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let proposal = AIAgentActionProposal(
            actionType: resolvedType,
            title: (title?.isEmpty == false) ? title! : defaultTitle,
            payloadText: payloadText.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        return (cleaned, proposal)
    }

    /// Strips any in-progress ```auranotch-action``` fence during live streaming so raw JSON doesn't flash in the bubble.
    public static func visibleStreamingText(from accumulated: String) -> String {
        if let fenceRange = accumulated.range(of: "```\(actionFenceLanguage)") {
            return String(accumulated[..<fenceRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return accumulated
    }

    /// Streams an OpenAI-compatible response with multi-turn context, real Vision image encoding,
    /// and model-driven structured action proposals. Never fabricates canned answers when unconfigured.
    public func streamReply(
        prompt: String,
        attachedImagePaths: [String],
        history: [AIChatMessage],
        model: AIModelPreset,
        customBaseURL: String,
        customModelName: String,
        apiKey: String,
        onDelta: @MainActor @escaping (String) -> Void
    ) async -> AIChatMessage {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let activeBadge = model == .customOpenAI
            ? (customModelName.isEmpty ? "Custom-AI" : customModelName)
            : model.displayName

        guard !trimmedKey.isEmpty else {
            let notice = """
            尚未配置 API Key，暂无法发起云端推理。

            请打开 **AuraNotch 主控制台 → AI 智能协作** 填入您的 API Key（将通过 **macOS 钥匙串 Keychain** 安全加密存储，不会明文写入配置文件），即可启用多轮对话、实时流式输出与图片视觉分析。
            """
            return AIChatMessage(
                role: .assistant,
                content: notice,
                modelBadge: "\(activeBadge) · 未配置"
            )
        }

        let baseURL = (model == .customOpenAI ? customBaseURL : model.defaultBaseURL)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        let modelIdentifier = model == .customOpenAI ? customModelName : model.rawValue

        guard let url = URL(string: "\(baseURL)/chat/completions") else {
            return AIChatMessage(
                role: .assistant,
                content: "⚠️ API Base URL 格式无效：`\(baseURL)`。请检查主控制台中的服务地址设置。",
                modelBadge: "\(activeBadge) · 配置错误"
            )
        }

        let payload = Self.buildRequestPayload(
            prompt: prompt,
            attachedImagePaths: attachedImagePaths,
            history: history,
            modelIdentifier: modelIdentifier,
            stream: true
        )

        guard let bodyData = try? JSONSerialization.data(withJSONObject: payload) else {
            return AIChatMessage(
                role: .assistant,
                content: "⚠️ 请求体序列化失败，请检查输入内容或图片附件。",
                modelBadge: "\(activeBadge) · 错误"
            )
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(trimmedKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 60.0
        request.httpBody = bodyData

        do {
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            guard let http = response as? HTTPURLResponse else {
                return AIChatMessage(
                    role: .assistant,
                    content: "⚠️ 未收到有效的 HTTP 响应，请检查网络连接。",
                    modelBadge: "\(activeBadge) · 网络异常"
                )
            }

            if !(200...299).contains(http.statusCode) {
                var errorSnippet = ""
                for try await line in bytes.lines {
                    errorSnippet += line
                    if errorSnippet.count > 300 { break }
                }
                let detail = errorSnippet.isEmpty ? "请检查 API Key、模型名称与额度。" : "\n```\n\(errorSnippet.prefix(240))\n```"
                return AIChatMessage(
                    role: .assistant,
                    content: "⚠️ 模型接口返回 **HTTP \(http.statusCode)**。\(detail)",
                    modelBadge: "\(activeBadge) · 请求失败"
                )
            }

            var accumulated = ""
            var nonSSEBuffer = ""
            var sawSSE = false

            for try await line in bytes.lines {
                if let delta = Self.parseSSEDeltaLine(line) {
                    sawSSE = true
                    accumulated += delta
                    let visible = Self.visibleStreamingText(from: accumulated)
                    if !visible.isEmpty {
                        await onDelta(visible)
                    }
                } else if !sawSSE {
                    nonSSEBuffer += line
                }
            }

            // Fallback for OpenAI-compatible gateways that return non-streamed JSON even when stream=true
            if !sawSSE, !nonSSEBuffer.isEmpty,
               let data = nonSSEBuffer.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let choices = json["choices"] as? [[String: Any]],
               let first = choices.first,
               let message = first["message"] as? [String: Any],
               let content = message["content"] as? String {
                accumulated = content
            }

            let trimmedFull = accumulated.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedFull.isEmpty else {
                return AIChatMessage(
                    role: .assistant,
                    content: "⚠️ 模型返回了空响应，请稍后重试或切换模型。",
                    modelBadge: "\(activeBadge) · 空响应"
                )
            }

            let (cleanedContent, proposal) = Self.extractAgentProposal(from: trimmedFull)
            let finalText = cleanedContent.isEmpty ? (proposal?.title ?? trimmedFull) : cleanedContent
            return AIChatMessage(
                role: .assistant,
                content: finalText,
                modelBadge: activeBadge,
                attachedImagePaths: [],
                agentActionProposal: proposal
            )
        } catch {
            return AIChatMessage(
                role: .assistant,
                content: "⚠️ 请求失败：\(error.localizedDescription)",
                modelBadge: "\(activeBadge) · 连接错误"
            )
        }
    }

    public func generateReply(
        prompt: String,
        attachedImagePaths: [String],
        history: [AIChatMessage] = [],
        model: AIModelPreset,
        customBaseURL: String,
        customModelName: String,
        apiKey: String
    ) async -> AIChatMessage {
        await streamReply(
            prompt: prompt,
            attachedImagePaths: attachedImagePaths,
            history: history,
            model: model,
            customBaseURL: customBaseURL,
            customModelName: customModelName,
            apiKey: apiKey,
            onDelta: { _ in }
        )
    }
}
