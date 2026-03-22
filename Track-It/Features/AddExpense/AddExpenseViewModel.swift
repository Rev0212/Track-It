import Foundation
import Combine

@MainActor
final class AddExpenseViewModel: ObservableObject {
    @Published var amountText: String = ""
    @Published var descriptionText: String = ""
    @Published var voicePhrase: String = ""
    @Published var selectedCategoryRaw: String = ExpenseCategory.other.rawValue
    @Published var validationMessage: String?
    @Published var isVoiceModeEnabled: Bool = true
    @Published var allowsFlexibleCategories: Bool = true
    @Published private(set) var lastCategorizationSource: String = "rule"

    private let categorizationService: CategorizationServiceProtocol
    private let aiCategorizationService: AppleIntelligenceCategorizationServiceProtocol
    private let voiceExpenseParser = VoiceExpenseParser()
    private let aiFallbackThreshold: Double = 0.70

    init(
        categorizationService: CategorizationServiceProtocol = CategorizationService(),
        aiCategorizationService: AppleIntelligenceCategorizationServiceProtocol = AppleIntelligenceCategorizationService()
    ) {
        self.categorizationService = categorizationService
        self.aiCategorizationService = aiCategorizationService
    }

    var parsedAmount: Decimal? {
        Decimal(string: amountText)
    }

    private func ruleBasedCategorization() -> CategorizationResult {
        categorizationService.categorize(
            description: descriptionText,
            allowsFlexibleCategories: allowsFlexibleCategories
        )
    }

    func autoCategorize() {
        let result = ruleBasedCategorization()
        selectedCategoryRaw = result.category.rawValue
        lastCategorizationSource = result.source
    }

    func autoCategorize(with learnedCategoryRaw: String?) {
        if let learnedCategoryRaw {
            selectedCategoryRaw = learnedCategoryRaw
            lastCategorizationSource = "learned"
            return
        }
        autoCategorize()
    }

    func autoCategorize(with learnedCategoryRaw: String?, candidateCategories: [CategoryOption]) async {
        if let learnedCategoryRaw,
           candidateCategories.contains(where: { $0.rawValue == learnedCategoryRaw }) {
            selectedCategoryRaw = learnedCategoryRaw
            lastCategorizationSource = "learned"
            return
        }

        let ruleResult = ruleBasedCategorization()
        if ruleResult.confidence >= aiFallbackThreshold {
            selectedCategoryRaw = ruleResult.category.rawValue
            lastCategorizationSource = ruleResult.source
            return
        }

        if let aiResult = await aiCategorizationService.classifyIfAvailable(
            description: descriptionText,
            candidateCategories: candidateCategories,
            allowsFlexibleCategories: allowsFlexibleCategories
        ) {
            selectedCategoryRaw = aiResult.categoryRaw
            lastCategorizationSource = aiResult.source
            return
        }

        selectedCategoryRaw = ruleResult.category.rawValue
        lastCategorizationSource = ruleResult.source
    }

    func parseVoicePhrase(with learnedCategoryRaw: String?) {
        let result = voiceExpenseParser.parse(voicePhrase)

        if let amount = result.amount {
            amountText = String(format: "%.2f", amount)
        }

        if !result.description.isEmpty {
            descriptionText = result.description
            autoCategorize(with: learnedCategoryRaw)
        }
    }

    func parseVoicePhrase(with learnedCategoryRaw: String?, candidateCategories: [CategoryOption]) async {
        let result = voiceExpenseParser.parse(voicePhrase)

        if let amount = result.amount {
            amountText = String(format: "%.2f", amount)
        }

        if !result.description.isEmpty {
            descriptionText = result.description
            await autoCategorize(with: learnedCategoryRaw, candidateCategories: candidateCategories)
        }
    }

    func validate() -> Bool {
        guard let amount = parsedAmount, amount > 0 else {
            validationMessage = "Please enter an amount"
            return false
        }

        validationMessage = nil
        return true
    }

    func resetEntry() {
        amountText = ""
        descriptionText = ""
        voicePhrase = ""
        selectedCategoryRaw = ExpenseCategory.other.rawValue
        validationMessage = nil
        lastCategorizationSource = "rule"
    }
}

