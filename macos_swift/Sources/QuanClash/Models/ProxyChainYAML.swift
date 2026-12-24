import Foundation

enum ProxyChainYAMLGenerator {
    static func validate(
        chain: ProxyChainModel,
        knownNodes: [String: ProxyNodeItem],
        strictDNS: Bool
    ) -> [ChainValidationIssue] {
        var issues: [ChainValidationIssue] = []

        if chain.groupName.isEmpty {
            issues.append(ChainValidationIssue(
                severity: .error,
                side: .chain,
                nodeName: nil,
                message: "链式代理名称不能为空"
            ))
        }
        if chain.entryNodes.isEmpty {
            issues.append(ChainValidationIssue(
                severity: .error,
                side: .entry,
                nodeName: nil,
                message: "入口跳点为空，请从下方节点池拖入或添加至少 1 个中转节点"
            ))
        }
        if chain.exitNodes.isEmpty {
            issues.append(ChainValidationIssue(
                severity: .error,
                side: .exit,
                nodeName: nil,
                message: "落地跳点为空，请从下方节点池拖入或添加至少 1 个落地节点"
            ))
        }

        let entrySet = Set(chain.entryNodes)
        let exitSet = Set(chain.exitNodes)
        for dup in entrySet.intersection(exitSet).sorted() {
            issues.append(ChainValidationIssue(
                severity: .error,
                side: .exit,
                nodeName: dup,
                message: "节点「\(dup)」不能同时出现在入口与落地两侧"
            ))
        }

        for name in chain.entryNodes {
            if let node = knownNodes[name] {
                if node.isProvider {
                    issues.append(ChainValidationIssue(
                        severity: .error,
                        side: .entry,
                        nodeName: name,
                        message: "入口节点「\(name)」来自外部 Provider，暂不支持直接作为静态入口"
                    ))
                }
            } else if !knownNodes.isEmpty {
                issues.append(ChainValidationIssue(
                    severity: .error,
                    side: .entry,
                    nodeName: name,
                    message: "入口节点「\(name)」在当前配置中不存在"
                ))
            }
        }

        for name in chain.exitNodes {
            if let node = knownNodes[name] {
                if let dialer = node.existingDialer, !dialer.isEmpty {
                    issues.append(ChainValidationIssue(
                        severity: .error,
                        side: .exit,
                        nodeName: name,
                        message: "落地节点「\(name)」已配置 dialer-proxy「\(dialer)」，无法二次嵌套"
                    ))
                }
                if node.isQuic, chain.entryNodes.contains(where: { knownNodes[$0]?.isQuic == true }) {
                    issues.append(ChainValidationIssue(
                        severity: .warning,
                        side: .exit,
                        nodeName: name,
                        message: "检测到 QUIC-over-QUIC（\(node.protocolName)），可能增加握手延迟或丢包"
                    ))
                }
            } else if !knownNodes.isEmpty {
                issues.append(ChainValidationIssue(
                    severity: .error,
                    side: .exit,
                    nodeName: name,
                    message: "落地节点「\(name)」在当前配置中不存在"
                ))
            }
        }

        if chain.failurePolicy == .directFallback && strictDNS {
            issues.append(ChainValidationIssue(
                severity: .warning,
                side: .chain,
                nodeName: nil,
                message: "已选择「直连回退」且当前处于严格防泄漏 DNS 模式，链路中断时可能暴露真实 IP"
            ))
        }

        return issues
    }

    static func render(chain: ProxyChainModel) -> String {
        let entryGroup = escape(chain.entryGroupName)
        let exitGroup = escape(chain.groupName)
        let entryList = chain.entryNodes.map { "\"\(escape($0))\"" }.joined(separator: ", ")

        let exitRefs: [String] = chain.exitNodes.map { "\"\(escape(chain.exitCopyName(for: $0)))\"" }
            + (chain.failurePolicy == .directFallback ? ["\"DIRECT\""] : [])

        let exitProxyLines: String
        if chain.exitNodes.isEmpty {
            exitProxyLines = "  # 请至少添加 1 个落地节点"
        } else {
            exitProxyLines = chain.exitNodes.map { member in
                let copyName = escape(chain.exitCopyName(for: member))
                return "  - { name: \"\(copyName)\", source: \"\(escape(member))\", dialer-proxy: \"\(entryGroup)\" }"
            }.joined(separator: "\n")
        }

        var extraEntryParams = ""
        if chain.entryStrategy == .urlTest {
            extraEntryParams = "\n    url: \"https://www.gstatic.com/generate_204\"\n    interval: \(chain.intervalSeconds)\n    tolerance: \(chain.toleranceMs)"
        }

        return """
        # QuanClash ProxyChain · \(chain.groupName)
        proxy-groups:
          - name: "\(entryGroup)"
            type: \(chain.entryStrategy.rawValue)\(extraEntryParams)
            proxies: [\(entryList)]
          - name: "\(exitGroup)"
            type: \(chain.exitStrategy.rawValue)
            proxies: [\(exitRefs.joined(separator: ", "))]
        proxies:
        \(exitProxyLines)
        """
    }

    private static func escape(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
