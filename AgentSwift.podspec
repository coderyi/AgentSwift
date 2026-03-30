Pod::Spec.new do |s|
  s.name             = 'AgentSwift'
  s.version          = '0.1.0'
  s.summary          = 'An iOS Agent SDK that lets LLMs use tools and reason in multi-step loops.'

  s.description      = <<-DESC
  AgentSwift is a Swift SDK for building AI Agents on iOS.
  It supports multi-step reasoning loops, tool calling, streaming output,
  and model providers.
                       DESC

  s.homepage         = 'https://github.com/coderyi/AgentSwift'
  s.license          = { :type => 'MIT', :file => 'LICENSE' }
  s.author           = { 'coderyi' => 'coderyi@foxmail.com' }
  s.source           = { :git => 'https://github.com/coderyi/AgentSwift.git', :tag => s.version.to_s }

  s.ios.deployment_target = '15.0'
  s.swift_version = '5.5'

  s.source_files = 'AgentSwift/**/*.swift'
end
