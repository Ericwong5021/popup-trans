import Foundation

enum SmartActionKind: String, Codable, Sendable {
    case translate
    case explain
    case ask
    case custom
}

struct SmartAction: Codable, Identifiable, Equatable, Sendable {
    let id: String
    var title: String
    var icon: String
    var prompt: String
    var isEnabled: Bool
    let kind: SmartActionKind

    var isBuiltIn: Bool {
        kind != .custom
    }

    static let builtIns = [
        SmartAction(
            id: "builtin.translate",
            title: "翻译",
            icon: "translate",
            prompt: "",
            isEnabled: true,
            kind: .translate
        ),
        SmartAction(
            id: "builtin.explain",
            title: "解释",
            icon: "text.book.closed",
            prompt: "",
            isEnabled: true,
            kind: .explain
        ),
        SmartAction(
            id: "builtin.ask",
            title: "问答",
            icon: "questionmark.bubble",
            prompt: "",
            isEnabled: true,
            kind: .ask
        )
    ]

    static func restored(from data: Data?) -> [SmartAction] {
        guard let data,
              let saved = try? JSONDecoder().decode([SmartAction].self, from: data) else {
            return builtIns
        }

        var actions: [SmartAction] = []
        for item in saved {
            if item.kind == .custom {
                let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
                let prompt = item.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !title.isEmpty, !prompt.isEmpty else { continue }
                actions.append(SmartAction(
                    id: item.id,
                    title: String(title.prefix(12)),
                    icon: item.icon.isEmpty ? "sparkles" : item.icon,
                    prompt: String(prompt.prefix(4_000)),
                    isEnabled: item.isEnabled,
                    kind: .custom
                ))
            } else if let builtIn = builtIns.first(where: { $0.id == item.id }),
                      !actions.contains(where: { $0.id == item.id }) {
                var restored = builtIn
                restored.isEnabled = item.isEnabled
                actions.append(restored)
            }
        }

        for (index, builtIn) in builtIns.enumerated() where !actions.contains(where: { $0.id == builtIn.id }) {
            actions.insert(builtIn, at: min(index, actions.count))
        }

        if !actions.contains(where: \.isEnabled),
           let index = actions.firstIndex(where: { $0.kind == .translate }) {
            actions[index].isEnabled = true
        }
        return actions
    }
}
