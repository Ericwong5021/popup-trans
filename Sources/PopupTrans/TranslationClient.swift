import Foundation

struct TranslationConfiguration: Sendable {
    let baseURL: String
    let apiKey: String
    let model: String
    let targetLanguage: String
    let alternateLanguage: String
}

struct TranslationClient: Sendable {
    func translate(_ text: String, configuration: TranslationConfiguration) async throws -> String {
        let endpoint = try endpointURL(from: configuration.baseURL)
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("Bearer \(configuration.apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let prompt = """
        You are a precise translation engine. Detect the source language. Translate into \(configuration.targetLanguage). If the source is already primarily \(configuration.targetLanguage), translate into \(configuration.alternateLanguage). Preserve meaning, tone, formatting, names, numbers, and URLs. Return only the translation without labels, notes, quotation marks, or markdown fences.
        """

        let body = ChatRequest(
            model: configuration.model,
            messages: [
                Message(role: "system", content: prompt),
                Message(role: "user", content: text)
            ]
        )
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw TranslationError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw TranslationError.server(status: http.statusCode, message: errorMessage(from: data))
        }
        guard let result = translatedText(from: data), !result.isEmpty else {
            throw TranslationError.missingContent
        }
        return result
    }

    private func endpointURL(from input: String) throws -> URL {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: trimmed),
              components.scheme == "https" || components.scheme == "http",
              components.host != nil else {
            throw TranslationError.invalidURL
        }

        var path = components.path
        while path.count > 1 && path.hasSuffix("/") {
            path.removeLast()
        }
        if path == "/" {
            path = ""
        }
        if path.hasSuffix("/chat/completions") {
            components.path = path
        } else if path.hasSuffix("/v1") {
            components.path = path + "/chat/completions"
        } else {
            components.path = path + "/v1/chat/completions"
        }
        guard let url = components.url else {
            throw TranslationError.invalidURL
        }
        return url
    }

    private func translatedText(from data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let choices = object["choices"] as? [[String: Any]],
           let message = choices.first?["message"] as? [String: Any],
           let value = contentText(message["content"]) {
            return value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let outputText = object["output_text"] as? String {
            return outputText.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let output = object["output"] as? [[String: Any]] {
            let texts = output.compactMap { item -> String? in
                guard let content = item["content"] as? [[String: Any]] else { return nil }
                return content.compactMap { $0["text"] as? String }.joined(separator: "\n")
            }
            let joined = texts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            return joined.isEmpty ? nil : joined
        }
        return nil
    }

    private func contentText(_ content: Any?) -> String? {
        if let text = content as? String {
            return text
        }
        if let parts = content as? [[String: Any]] {
            return parts.compactMap { $0["text"] as? String }.joined(separator: "\n")
        }
        return nil
    }

    private func errorMessage(from data: Data) -> String {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return "服务返回了无法识别的错误"
        }
        if let error = object["error"] as? [String: Any], let message = error["message"] as? String {
            return message
        }
        if let message = object["message"] as? String {
            return message
        }
        return String(data: data, encoding: .utf8) ?? "请求失败"
    }
}

private struct ChatRequest: Encodable, Sendable {
    let model: String
    let messages: [Message]
}

private struct Message: Encodable, Sendable {
    let role: String
    let content: String
}

enum TranslationError: LocalizedError {
    case invalidURL
    case invalidResponse
    case missingContent
    case server(status: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "API 地址无效"
        case .invalidResponse:
            return "没有收到有效响应"
        case .missingContent:
            return "模型没有返回翻译内容"
        case .server(let status, let message):
            return "请求失败（\(status)）：\(message)"
        }
    }
}
