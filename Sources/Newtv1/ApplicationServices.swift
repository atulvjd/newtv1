import Foundation
import Newtv1Core

@MainActor enum ProviderCredentials {
    static func resolve(_ provider: AIProvider) async throws -> String {
        if provider == .chatGPT { return try await ChatGPTConnection.shared.accessToken() }
        guard let key = try KeychainStore.load(provider: provider) else { throw Newtv1Failure("Connect " + provider.title + " in Settings → AI.") }
        return key
    }
}

enum WorkflowTeaching {
    static func replacing(_ id: UUID?, name: String, commands: String, in workflows: [Workflow]) throws -> [Workflow] {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !commands.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw Newtv1Failure("Give the workflow a name and at least one command.") }
        guard !workflows.contains(where: { $0.id != id && $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) else { throw Newtv1Failure("That workflow name is already taken.") }
        let workflow = Workflow(id: id ?? UUID(), name: name, commands: commands)
        var proposed = workflows.filter { $0.id != id }; proposed.append(workflow)
        _ = try WorkflowResolver().expand(CommandPlan(transcript: name, actions: [.workflow(name)]), workflows: proposed)
        return proposed
    }
}

enum TaskOrchestrator {
    static func begin(_ goal: String, provider: AIProvider, jobs: inout [AgentJob]) -> AgentJob {
        var job = AgentJob(goal: goal)
        job.provider = provider.rawValue
        job.conversation = [ConversationTurn(role: "user", content: String(goal.prefix(4000)))]
        jobs.insert(job, at: 0); jobs = Array(jobs.prefix(25))
        return job
    }
}

enum TaskHistory {
    static func restore(_ tasksURL: URL) -> [AgentJob]? {
        guard let size = try? tasksURL.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 2_000_000,
              let data = try? Data(contentsOf: tasksURL), var jobs = try? JSONDecoder().decode([AgentJob].self, from: data) else { return nil }
        jobs = Array(jobs.prefix(25))
        for i in jobs.indices where [.planning, .running, .review].contains(jobs[i].status) {
            jobs[i].status = .cancelled; jobs[i].detail = "Interrupted by app restart. Inspect the app and review remaining steps before continuing."
        }
        return jobs
    }
}

@MainActor final class UndoJournal {
    typealias Entry = (String, () async throws -> Void)
    private var entries: [Entry] = []
    var count: Int { entries.count }
    var isEmpty: Bool { entries.isEmpty }
    func append(_ entry: Entry) { entries.append(entry) }
    func clear() { entries.removeAll() }
    func take() -> [Entry] {
        defer { clear() }
        return Array(entries.reversed())
    }
}

@MainActor enum CommandExecution {
    static func perform(_ action: Action, using automation: Automation, journal: UndoJournal) async throws -> String {
        let inverse = try? await automation.captureUndo(action)
        try Task.checkCancellation()
        let result = try await automation.execute(action)
        if let inverse { journal.append((action.summary, inverse)) }
        return result
    }
}
