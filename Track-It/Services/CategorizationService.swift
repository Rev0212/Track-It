import Foundation

struct CategorizationResult {
    let category: ExpenseCategory
    let confidence: Double
    let source: String
}

protocol CategorizationServiceProtocol {
    func categorize(description: String, allowsFlexibleCategories: Bool) -> CategorizationResult
}

struct CategorizationService: CategorizationServiceProtocol {
    static let defaultKeywordMap: [ExpenseCategory: Set<String>] = [
        .foodDining: ["lunch", "dinner", "tea", "coffee", "zomato", "swiggy", "restaurant"],
        .fruits: [
            "fruit", "fruits", "apple", "banana", "orange", "mango", "grape", "grapes", "papaya", "guava",
            "pineapple", "watermelon", "muskmelon", "kiwi", "pomegranate", "strawberry", "blueberry", "pear",
            "peach", "plum", "cherry", "coconut", "dragonfruit", "jackfruit", "lychee", "sapota"
        ],
        .transport: ["bus", "auto", "rapido", "ola", "uber", "metro", "fuel", "petrol"],
        .shopping: ["amazon", "flipkart", "myntra", "clothes", "shoes", "grocery", "groceries"],
        .health: ["medicine", "doctor", "pharmacy", "hospital", "apollo"],
        .entertainment: ["netflix", "movie", "film", "flim", "cinema", "spotify", "game", "prime"],
        .billsUtilities: ["electricity", "wifi", "water", "rent", "recharge"],
        .education: ["course", "book", "udemy", "fees", "school"],
        .travel: ["hotel", "flight", "booking", "train", "trip"]
    ]

    private static let fruitKeywords: Set<String> = [
        "apple", "banana", "orange", "mango", "grape", "grapes", "papaya", "guava", "pineapple",
        "watermelon", "muskmelon", "kiwi", "pomegranate", "strawberry", "blueberry", "pear", "peach",
        "plum", "cherry", "coconut", "dragonfruit", "jackfruit", "lychee", "sapota"
    ]

    private let keywordMap: [ExpenseCategory: Set<String>] = Self.defaultKeywordMap

    func categorize(description: String, allowsFlexibleCategories: Bool) -> CategorizationResult {
        let normalized = description
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !normalized.isEmpty else {
            return CategorizationResult(category: .other, confidence: 0.0, source: "rule")
        }

        var matchedCategory: ExpenseCategory = .other
        var bestScore: Double = 0.0

        for (category, keywords) in keywordMap {
            for keyword in keywords {
                if normalized == keyword {
                    return CategorizationResult(category: category, confidence: 0.95, source: "rule")
                }

                if normalized.contains(keyword) {
                    let score = 0.75
                    if score > bestScore {
                        bestScore = score
                        matchedCategory = category
                    }
                }
            }
        }

        if matchedCategory == .other {
            if looksLikeFruitExpense(normalized) {
                return CategorizationResult(category: .fruits, confidence: 0.9, source: "smart")
            }

            if allowsFlexibleCategories, normalized.contains("market") || normalized.contains("produce") {
                return CategorizationResult(category: .shopping, confidence: 0.7, source: "smart")
            }

            return CategorizationResult(category: .other, confidence: 0.4, source: "rule")
        }

        return CategorizationResult(category: matchedCategory, confidence: bestScore, source: "rule")
    }

    private func looksLikeFruitExpense(_ text: String) -> Bool {
        let tokens = tokenize(text)
        return !tokens.isDisjoint(with: Self.fruitKeywords)
    }

    private func tokenize(_ text: String) -> Set<String> {
        let separators = CharacterSet.alphanumerics.inverted
        return Set(
            text
                .components(separatedBy: separators)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        )
    }
}
