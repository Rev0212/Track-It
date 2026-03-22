import Foundation

struct AICategorizationResult {
    let categoryRaw: String
    let confidence: Double
    let source: String
}

protocol AppleIntelligenceCategorizationServiceProtocol {
    func classifyIfAvailable(
        description: String,
        candidateCategories: [CategoryOption],
        allowsFlexibleCategories: Bool
    ) async -> AICategorizationResult?
}

struct AppleIntelligenceCategorizationService: AppleIntelligenceCategorizationServiceProtocol {
    func classifyIfAvailable(
        description: String,
        candidateCategories: [CategoryOption],
        allowsFlexibleCategories: Bool
    ) async -> AICategorizationResult? {
        guard !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }

        guard #available(iOS 18.0, *) else {
            return nil
        }

        // Apple Intelligence hook point:
        // Replace this with native categorization APIs when available in the deployment target.
        // For now, we keep an ultra-light semantic fallback so the pipeline is active.
        return semanticFallback(
            description: description,
            candidateCategories: candidateCategories,
            allowsFlexibleCategories: allowsFlexibleCategories
        )
    }

    private func semanticFallback(
        description: String,
        candidateCategories: [CategoryOption],
        allowsFlexibleCategories: Bool
    ) -> AICategorizationResult? {
        let normalized = description.lowercased()
        let tokens = Set(
            normalized
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { !$0.isEmpty }
        )

        for option in candidateCategories {
            let nameTokens = Set(
                option.displayName
                    .lowercased()
                    .components(separatedBy: CharacterSet.alphanumerics.inverted)
                    .filter { !$0.isEmpty }
            )

            if !tokens.isDisjoint(with: nameTokens) {
                return AICategorizationResult(
                    categoryRaw: option.rawValue,
                    confidence: allowsFlexibleCategories ? 0.72 : 0.68,
                    source: "ai-fallback"
                )
            }
        }

        return nil
    }
}