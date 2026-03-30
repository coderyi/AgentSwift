# AgentSwift



`AgentSwift` 是一个面向 iOS 的轻量 Agent SDK。它把大模型调用、工具调用、多步推理循环和流式事件封装成统一的 Swift API，适合在 App 中快速构建可用的 AI Agent。



## 特性

- 简洁的 Agent API：`run()`、`stream()`、`reset()`
- 内置多步 Agent Loop，支持 `maxSteps`
- 支持 Tool Calling
- 支持流式事件：`token`、`step`、`toolCall`、`toolResult`

## 要求

- iOS 15.0+

## 安装

目前通过 CocoaPods 安装：

```ruby
pod 'AgentSwift'
```

## 快速开始

下面是一个最小可运行示例，展示：
- 初始化 Agent
- 定义 Tool
- 使用 `run()` 获取最终结果

```swift
import AgentSwift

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

let agent = Agent(
    model: .deepSeek(
        apiKey: "YOUR_DEEPSEEK_API_KEY",
        model: "deepseek-chat"
    ),
    tools: [weatherTool],
    system: "You are a helpful assistant. Use tools when needed.",
    maxSteps: 4
)

let result = try await agent.run("What's the weather in Shanghai?")
print(result.text)
print("steps:", result.steps)
```

## 流式输出

如果你希望实时显示模型输出和中间步骤，使用 `stream()`：

```swift
for await event in agent.stream("What's the weather in Shanghai?") {
    switch event {
    case .step(let step):
        print("step:", step)

    case .token(let text):
        print(text, terminator: "")

    case .toolCall(let name):
        print("\ncalling tool:", name)

    case .toolResult(let name, let output):
        print("tool result:", name, output)

    case .done(let result):
        print("\nfinished in", result.steps, "steps")

    case .error(let error):
        print("error:", error.localizedDescription)
    }
}
```

`stream()` 适合聊天 UI、调试 Agent 行为和展示中间过程。  
`run()` 适合只关心最终结果的业务场景。

## 多轮对话与重置

`Agent` 会自动保存历史消息，因此可以直接进行多轮对话：

```swift
let first = try await agent.run("What's the weather in Shanghai?")
print(first.text)

let second = try await agent.run("What city did I ask about?")
print(second.text)
```

如果你想清空上下文，调用：

```swift
agent.reset()
```

当前历史消息也可以导出：

```swift
let messages = agent.messages
```


## 自定义 Tool

`Tool` 的本质是：
- 一个名字
- 一段描述
- 一份 JSON Schema
- 一个异步执行闭包

例如：

```swift
let calculator = Tool(
    name: "add_numbers",
    description: "Add two numbers",
    schema: JSONSchema(
        type: "object",
        properties: [
            "a": .init(type: "number", description: "First number"),
            "b": .init(type: "number", description: "Second number")
        ],
        required: ["a", "b"]
    )
) { args async throws in
    let a = args.number("a") ?? 0
    let b = args.number("b") ?? 0
    return String(a + b)
}
```

如果你需要更强类型的参数，也可以使用：

```swift
let payload = try args.decode(YourDecodableType.self)
```


## License

MIT. See [LICENSE](LICENSE).
