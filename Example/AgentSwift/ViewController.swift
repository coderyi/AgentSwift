//
//  ViewController.swift
//  AgentSwift
//
//  Created by coderyi on 03/30/2026.
//  Copyright (c) 2026 coderyi. All rights reserved.
//

import UIKit
import AgentSwift

final class ViewController: UIViewController {

    private enum DemoKey {
        static let deepSeek = "YOUR_DEEPSEEK_API_KEY"
    }

    private let introText = """
    AgentSwift Example

    This example shows 3 core features:
    1. agent.stream()
    2. agent.run()
    3. agent.reset()

    Try this:
    - Ask: What's the weather in Shanghai?
    - Then ask: What city did I ask about?
    - Tap Reset
    """

    private let textView = UITextView()
    private let inputField = UITextField()
    private let streamButton = UIButton(type: .system)
    private let runButton = UIButton(type: .system)
    private let resetButton = UIButton(type: .system)

    private var agent: Agent?
    private var currentTask: Task<Void, Never>?
    private var executionID = UUID()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "AgentSwift Example"
        setupUI()
        setupAgent()
    }

    deinit {
        currentTask?.cancel()
    }

    private func setupUI() {
        view.backgroundColor = .systemBackground

        textView.isEditable = false
        textView.font = .monospacedSystemFont(ofSize: 14, weight: .regular)
        textView.backgroundColor = .secondarySystemBackground
        textView.layer.cornerRadius = 12
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        textView.text = introText
        textView.translatesAutoresizingMaskIntoConstraints = false

        inputField.placeholder = "Ask something..."
        inputField.borderStyle = .roundedRect
        inputField.returnKeyType = .done
        inputField.delegate = self
        inputField.translatesAutoresizingMaskIntoConstraints = false

        streamButton.setTitle("Stream", for: .normal)
        streamButton.addTarget(self, action: #selector(streamTapped), for: .touchUpInside)

        runButton.setTitle("Run", for: .normal)
        runButton.addTarget(self, action: #selector(runTapped), for: .touchUpInside)

        resetButton.setTitle("Reset", for: .normal)
        resetButton.addTarget(self, action: #selector(resetTapped), for: .touchUpInside)

        let actionRow = UIStackView(arrangedSubviews: [streamButton, runButton, resetButton])
        actionRow.axis = .horizontal
        actionRow.spacing = 8
        actionRow.distribution = .fillEqually
        actionRow.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(textView)
        view.addSubview(inputField)
        view.addSubview(actionRow)

        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            inputField.topAnchor.constraint(equalTo: textView.bottomAnchor, constant: 12),
            inputField.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            inputField.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            actionRow.topAnchor.constraint(equalTo: inputField.bottomAnchor, constant: 12),
            actionRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            actionRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            actionRow.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),

            textView.heightAnchor.constraint(greaterThanOrEqualToConstant: 320)
        ])
    }

    private func setupAgent() {
        guard DemoKey.deepSeek != "YOUR_DEEPSEEK_API_KEY" else {
            appendLog("\n[Config] Set your DeepSeek API key in ViewController.swift first.\n")
            updateButtons(isRunning: false)
            return
        }

        let weatherTool = Tool(
            name: "get_weather",
            description: "Get the current weather for a city",
            schema: JSONSchema(
                type: "object",
                properties: [
                    "city": .init(type: "string", description: "The city name")
                ],
                required: ["city"]
            )
        ) { args async throws in
            let city = args.string("city") ?? "unknown"
            return "The weather in \(city) is sunny, 22°C."
        }

        agent = Agent(
            model: .deepSeek(apiKey: DemoKey.deepSeek),
            tools: [weatherTool],
            system: "You are a helpful assistant. Use the weather tool when needed.",
            maxSteps: 4
        )

        updateButtons(isRunning: false)
    }

    @objc private func streamTapped() {
        runRequest(using: .stream)
    }

    @objc private func runTapped() {
        runRequest(using: .run)
    }

    @objc private func resetTapped() {
        cancelCurrentTask()
        agent?.reset()
        textView.text = introText
        appendLog("\n[Reset] agent.reset() cleared the conversation.\n")
    }

    private func runRequest(using mode: RequestMode) {
        guard let input = inputField.text?.trimmingCharacters(in: .whitespacesAndNewlines), !input.isEmpty else {
            return
        }
        guard agent != nil else {
            appendLog("\n[Config] DeepSeek API key is missing.\n")
            return
        }

        inputField.text = ""
        appendLog("\n\nYou: \(input)\n")
        updateButtons(isRunning: true)

        let currentExecutionID = UUID()
        executionID = currentExecutionID

        currentTask = Task { [weak self] in
            guard let self else { return }

            switch mode {
            case .stream:
                await self.runStream(input: input, executionID: currentExecutionID)
            case .run:
                await self.runOnce(input: input, executionID: currentExecutionID)
            }
        }
    }

    private func runStream(input: String, executionID: UUID) async {
        guard let agent else { return }

        await MainActor.run {
            guard self.executionID == executionID else { return }
            self.appendLog("Assistant (stream): ")
        }

        for await event in agent.stream(input) {
            switch event {
            case .step(let step):
                await MainActor.run {
                    guard self.executionID == executionID else { return }
                    self.appendLog("\n[step \(step)] ")
                }

            case .token(let text):
                await MainActor.run {
                    guard self.executionID == executionID else { return }
                    self.appendLog(text)
                }

            case .toolCall(let name):
                await MainActor.run {
                    guard self.executionID == executionID else { return }
                    self.appendLog("\n[toolCall] \(name)\n")
                }

            case .toolResult(let name, let output):
                await MainActor.run {
                    guard self.executionID == executionID else { return }
                    self.appendLog("[toolResult] \(name): \(output)\n")
                }

            case .done(let result):
                await MainActor.run {
                    guard self.executionID == executionID else { return }
                    self.appendLog("\n[done] steps = \(result.steps)\n")
                    self.updateButtons(isRunning: false)
                }

            case .error(let error):
                await MainActor.run {
                    guard self.executionID == executionID else { return }
                    self.appendLog("\n[error] \(self.message(for: error))\n")
                    self.updateButtons(isRunning: false)
                }
            }
        }
    }

    private func runOnce(input: String, executionID: UUID) async {
        guard let agent else { return }

        await MainActor.run {
            guard self.executionID == executionID else { return }
            self.appendLog("Assistant (run): waiting...\n")
        }

        do {
            let result = try await agent.run(input)
            await MainActor.run {
                guard self.executionID == executionID else { return }
                self.appendLog("Assistant (run): \(result.text)\n")
                self.appendLog("[result] steps = \(result.steps)\n")
                self.updateButtons(isRunning: false)
            }
        } catch {
            await MainActor.run {
                guard self.executionID == executionID else { return }
                self.appendLog("[error] \(self.message(for: error))\n")
                self.updateButtons(isRunning: false)
            }
        }
    }

    private func message(for error: Error) -> String {
        if let agentError = error as? AgentError {
            return agentError.localizedDescription
        }
        return error.localizedDescription
    }

    private func appendLog(_ text: String) {
        textView.text = (textView.text ?? "") + text
        guard !textView.text.isEmpty else { return }
        let bottom = NSRange(location: textView.text.count - 1, length: 1)
        textView.scrollRangeToVisible(bottom)
    }

    private func cancelCurrentTask() {
        executionID = UUID()
        currentTask?.cancel()
        currentTask = nil
        updateButtons(isRunning: false)
    }

    private func updateButtons(isRunning: Bool) {
        let hasAgent = agent != nil
        streamButton.isEnabled = hasAgent && !isRunning
        runButton.isEnabled = hasAgent && !isRunning
        resetButton.isEnabled = !isRunning
        inputField.isEnabled = !isRunning
    }
}

private enum RequestMode {
    case stream
    case run
}

extension ViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        runTapped()
        return true
    }
}
