import Foundation

public struct LayerBuildResult: Sendable {
    public var caps: [String: KeyCap]
    public var total: Int
    public var hidden: Int

    public init(caps: [String: KeyCap] = [:], total: Int = 0, hidden: Int = 0) {
        self.caps = caps
        self.total = total
        self.hidden = hidden
    }
}

/// Turns flattened keymap bindings into per-cap hints for one
/// (mode, modifiers, prefix) state.
public final class HintIndex: Sendable {
    public let bindings: [Binding]
    private let layoutCodes: Set<String>

    public init(bindings: [Binding], layoutCodes: Set<String>) {
        self.bindings = bindings
        self.layoutCodes = layoutCodes
    }

    public func build(
        mode: VimMode,
        modifiers: Set<Modifier>,
        prefix: [KeyToken],
        operatorKey: KeyToken?
    ) -> LayerBuildResult {
        let activeModifiers: Set<Modifier> = mode == .off ? modifiers : modifiers.subtracting([.shift])
        var groups: [String: [Candidate]] = [:]
        var total = 0
        var hidden = 0

        for binding in bindings {
            guard binding.modes.contains(mode) else { continue }

            if mode == .operatorPending, let op = binding.operatorPrefix {
                guard let operatorKey, op == operatorKey else { continue }
            }

            let effectivePrefix: [KeyToken]
            if let op = binding.operatorPrefix {
                effectivePrefix = [op]
            } else if mode == .operatorPending {
                effectivePrefix = []
            } else {
                effectivePrefix = prefix
            }

            guard binding.sequence.count >= effectivePrefix.count,
                  Array(binding.sequence.prefix(effectivePrefix.count)) == effectivePrefix else {
                continue
            }
            let nextIndex = effectivePrefix.count
            guard nextIndex < binding.sequence.count else { continue }

            let token = binding.sequence[nextIndex]
            guard token.modifiers == activeModifiers else { continue }
            guard let code = KeySyntax.physicalCode(for: token.key), layoutCodes.contains(code) else {
                hidden += 1
                continue
            }

            let isLeaf = nextIndex == binding.sequence.count - 1
            let candidate = Candidate(
                binding: binding,
                token: token,
                code: code,
                isLeaf: isLeaf,
                label: isLeaf ? binding.displayLabel : (binding.leadingLabel ?? "…")
            )
            groups[code, default: []].append(candidate)
            total += 1
        }

        var caps: [String: KeyCap] = [:]
        for (code, candidates) in groups {
            let ordered = Self.dedupe(candidates).sorted(by: Self.priority)
            guard let primary = ordered.first else { continue }
            let deduped = ordered

            var tooltip = primary.binding.tooltip
            let others = deduped.filter {
                $0.binding.id != primary.binding.id && $0.binding.action != primary.binding.action
            }
            if !others.isEmpty {
                let lines = others.prefix(4).map {
                    "• \($0.binding.displayLabel)  \($0.binding.sequence.map(\.display).joined(separator: " "))"
                }
                tooltip += "\n" + lines.joined(separator: "\n")
                if others.count > 4 {
                    tooltip += "\n… \(others.count - 4) more"
                }
            }

            caps[code] = KeyCap(
                code: code,
                label: primary.label,
                icon: primary.binding.icon,
                tooltip: tooltip,
                hasMore: !primary.isLeaf || deduped.contains(where: { !$0.isLeaf }),
                count: deduped.count,
                sequence: primary.binding.sequence,
                bindings: deduped.map(\.binding)
            )
        }

        return LayerBuildResult(caps: caps, total: total, hidden: hidden)
    }

    /// True when pressing this token could continue a multi-chord binding in
    /// the given mode. Used to start prefix tracking.
    public func sequencesStarting(with token: KeyToken, mode: VimMode) -> [Binding] {
        bindings.filter {
            $0.modes.contains(mode)
                && $0.operatorPrefix == nil
                && $0.sequence.count > 1
                && $0.sequence.first == token
        }
    }

    /// True when at least one binding in `mode` starts with `tokens`.
    public func matchesPrefix(_ tokens: [KeyToken], mode: VimMode) -> Bool {
        bindings.contains {
            $0.modes.contains(mode)
                && $0.operatorPrefix == nil
                && $0.sequence.count >= tokens.count
                && Array($0.sequence.prefix(tokens.count)) == tokens
        }
    }

    /// True when some binding in `mode` extends `tokens` by at least one chord.
    public func hasExtension(_ tokens: [KeyToken], mode: VimMode) -> Bool {
        bindings.contains {
            $0.modes.contains(mode)
                && $0.operatorPrefix == nil
                && $0.sequence.count > tokens.count
                && Array($0.sequence.prefix(tokens.count)) == tokens
        }
    }

    private struct Candidate {
        var binding: Binding
        var token: KeyToken
        var code: String
        var isLeaf: Bool
        var label: String
    }

    private static func dedupe(_ candidates: [Candidate]) -> [Candidate] {
        var seen = [String: Candidate]()
        var order: [String] = []
        for candidate in candidates {
            let key = "\(candidate.binding.action)|\(candidate.binding.sequence.map(\.id).joined(separator: " "))"
            if let existing = seen[key] {
                if candidate.binding.source.rank > existing.binding.source.rank {
                    seen[key] = candidate
                }
            } else {
                seen[key] = candidate
                order.append(key)
            }
        }
        return order.compactMap { seen[$0] }
    }

    /// Prefer the unshifted letter when `k` and `K` share one physical cap.
    private static func caseRank(_ token: KeyToken) -> Int {
        guard token.key.count == 1, let first = token.key.first, first.isLetter else { return 1 }
        return first.isLowercase ? 0 : 1
    }

    /// Higher-priority hints first: source, then complete over partial
    /// sequences, then shorter sequences, then lowercase over shifted letters,
    /// then a stable action-id tiebreak.
    private static func priority(_ lhs: Candidate, _ rhs: Candidate) -> Bool {
        if lhs.binding.source.rank != rhs.binding.source.rank {
            return lhs.binding.source.rank > rhs.binding.source.rank
        }
        if lhs.isLeaf != rhs.isLeaf {
            return lhs.isLeaf && !rhs.isLeaf
        }
        if lhs.binding.sequence.count != rhs.binding.sequence.count {
            return lhs.binding.sequence.count < rhs.binding.sequence.count
        }
        if Self.caseRank(lhs.token) != Self.caseRank(rhs.token) {
            return Self.caseRank(lhs.token) < Self.caseRank(rhs.token)
        }
        return lhs.binding.id < rhs.binding.id
    }
}
