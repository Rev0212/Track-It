import CoreData
import Foundation

struct DataRepository {
    private enum Entity {
        static let profile = "UserProfile"
        static let expense = "Expense"
        static let mapping = "CategoryMapping"
        static let budget = "Budget"
    }

    static func createProfile(name: String, in context: NSManagedObjectContext) throws -> ProfileModel {
        let profile = NSEntityDescription.insertNewObject(forEntityName: Entity.profile, into: context)
        let id = UUID()
        let now = Date()

        profile.setValue(id, forKey: "id")
        profile.setValue(name, forKey: "name")
        profile.setValue(now, forKey: "createdAt")

        try context.save()
        return ProfileModel(id: id, name: name, createdAt: now)
    }

    static func fetchProfiles(in context: NSManagedObjectContext) throws -> [ProfileModel] {
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.profile)
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]
        let rows = try context.fetch(request)

        return rows.compactMap { row in
            guard
                let id = row.value(forKey: "id") as? UUID,
                let name = row.value(forKey: "name") as? String,
                let createdAt = row.value(forKey: "createdAt") as? Date
            else {
                return nil
            }
            return ProfileModel(id: id, name: name, createdAt: createdAt)
        }
    }

    static func deleteProfile(profileId: UUID, in context: NSManagedObjectContext) throws {
        let profileRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.profile)
        profileRequest.predicate = NSPredicate(format: "id == %@", profileId as CVarArg)

        let expenseRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.expense)
        expenseRequest.predicate = NSPredicate(format: "userId == %@", profileId as CVarArg)

        let mappingRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.mapping)
        mappingRequest.predicate = NSPredicate(format: "userId == %@", profileId as CVarArg)

        let budgetRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.budget)
        budgetRequest.predicate = NSPredicate(format: "userId == %@", profileId as CVarArg)

        let profiles = try context.fetch(profileRequest)
        let expenses = try context.fetch(expenseRequest)
        let mappings = try context.fetch(mappingRequest)
        let budgets = try context.fetch(budgetRequest)

        (profiles + expenses + mappings + budgets).forEach(context.delete)
        try context.save()
    }

    static func addExpense(
        userId: UUID,
        amount: Double,
        descriptionText: String,
        category: ExpenseCategory,
        date: Date,
        in context: NSManagedObjectContext
    ) throws {
        try addExpense(
            userId: userId,
            amount: amount,
            descriptionText: descriptionText,
            categoryRaw: category.rawValue,
            date: date,
            in: context
        )
    }

    static func addExpense(
        userId: UUID,
        amount: Double,
        descriptionText: String,
        categoryRaw: String,
        date: Date,
        in context: NSManagedObjectContext
    ) throws {
        let expense = NSEntityDescription.insertNewObject(forEntityName: Entity.expense, into: context)
        let id = UUID()
        let now = Date()

        expense.setValue(id, forKey: "id")
        expense.setValue(userId, forKey: "userId")
        expense.setValue(amount, forKey: "amount")
        expense.setValue(descriptionText, forKey: "descriptionText")
        expense.setValue(categoryRaw, forKey: "categoryRaw")
        expense.setValue(date, forKey: "date")
        expense.setValue(now, forKey: "createdAt")
        expense.setValue(now, forKey: "updatedAt")

        try context.save()
    }

    static func fetchExpenses(userId: UUID, in context: NSManagedObjectContext) throws -> [ExpenseModel] {
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.expense)
        request.predicate = NSPredicate(format: "userId == %@", userId as CVarArg)
        request.sortDescriptors = [NSSortDescriptor(key: "date", ascending: false)]
        let rows = try context.fetch(request)

        return rows.compactMap { row in
            guard
                let id = row.value(forKey: "id") as? UUID,
                let fetchedUserId = row.value(forKey: "userId") as? UUID,
                let amount = row.value(forKey: "amount") as? Double,
                let descriptionText = row.value(forKey: "descriptionText") as? String,
                let categoryRaw = row.value(forKey: "categoryRaw") as? String,
                let date = row.value(forKey: "date") as? Date,
                let createdAt = row.value(forKey: "createdAt") as? Date,
                let updatedAt = row.value(forKey: "updatedAt") as? Date
            else {
                return nil
            }

            return ExpenseModel(
                id: id,
                userId: fetchedUserId,
                amount: amount,
                descriptionText: descriptionText,
                categoryRaw: categoryRaw,
                date: date,
                createdAt: createdAt,
                updatedAt: updatedAt
            )
        }
    }

    static func updateExpense(
        expenseId: UUID,
        amount: Double,
        descriptionText: String,
        category: ExpenseCategory,
        date: Date,
        userId: UUID,
        in context: NSManagedObjectContext
    ) throws {
        try updateExpense(
            expenseId: expenseId,
            amount: amount,
            descriptionText: descriptionText,
            categoryRaw: category.rawValue,
            date: date,
            userId: userId,
            in: context
        )
    }

    static func updateExpense(
        expenseId: UUID,
        amount: Double,
        descriptionText: String,
        categoryRaw: String,
        date: Date,
        userId: UUID,
        in context: NSManagedObjectContext
    ) throws {
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.expense)
        request.predicate = NSPredicate(format: "id == %@", expenseId as CVarArg)
        request.fetchLimit = 1

        guard let row = try context.fetch(request).first else { return }

        row.setValue(amount, forKey: "amount")
        row.setValue(descriptionText, forKey: "descriptionText")
        row.setValue(categoryRaw, forKey: "categoryRaw")
        row.setValue(date, forKey: "date")
        row.setValue(Date(), forKey: "updatedAt")

        try saveCategoryLearningRaw(keyword: descriptionText, categoryRaw: categoryRaw, userId: userId, in: context)
        try context.save()
    }

    static func deleteExpense(expenseId: UUID, in context: NSManagedObjectContext) throws {
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.expense)
        request.predicate = NSPredicate(format: "id == %@", expenseId as CVarArg)
        request.fetchLimit = 1

        guard let row = try context.fetch(request).first else { return }
        context.delete(row)
        try context.save()
    }

    static func learnedCategory(for descriptionText: String, userId: UUID, in context: NSManagedObjectContext) throws -> ExpenseCategory? {
        guard let raw = try learnedCategoryRaw(for: descriptionText, userId: userId, in: context) else {
            return nil
        }

        return ExpenseCategory(rawValue: raw)
    }

    static func learnedCategoryRaw(for descriptionText: String, userId: UUID, in context: NSManagedObjectContext) throws -> String? {
        let normalizedInput = normalizeKeyword(descriptionText)

        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.mapping)
        request.predicate = NSPredicate(format: "userId == %@ AND keyword == %@", userId as CVarArg, normalizedInput)
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]
        request.fetchLimit = 1

        guard
            let row = try context.fetch(request).first
        else {
            // Fallback to contains-match so user mappings still work with longer spoken phrases.
            let allRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.mapping)
            allRequest.predicate = NSPredicate(format: "userId == %@", userId as CVarArg)
            allRequest.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]

            let allRows = try context.fetch(allRequest)
            for candidate in allRows {
                guard
                    let keyword = candidate.value(forKey: "keyword") as? String,
                    !keyword.isEmpty,
                    normalizedInput.contains(keyword),
                    let raw = candidate.value(forKey: "categoryRaw") as? String
                else {
                    continue
                }

                return raw
            }

            return nil
        }

        guard let raw = row.value(forKey: "categoryRaw") as? String else {
            return nil
        }

        return raw
    }

    static func saveCategoryLearning(keyword: String, category: ExpenseCategory, userId: UUID, in context: NSManagedObjectContext) throws {
        try saveCategoryLearningRaw(keyword: keyword, categoryRaw: category.rawValue, userId: userId, in: context)
    }

    static func saveCategoryLearningRaw(keyword: String, categoryRaw: String, userId: UUID, in context: NSManagedObjectContext) throws {
        let normalized = normalizeKeyword(keyword)
        guard !normalized.isEmpty else { return }

        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.mapping)
        request.predicate = NSPredicate(format: "userId == %@ AND keyword == %@", userId as CVarArg, normalized)
        request.fetchLimit = 1

        if let row = try context.fetch(request).first {
            row.setValue(categoryRaw, forKey: "categoryRaw")
            row.setValue(Date(), forKey: "createdAt")
        } else {
            let mapping = NSEntityDescription.insertNewObject(forEntityName: Entity.mapping, into: context)
            mapping.setValue(UUID(), forKey: "id")
            mapping.setValue(userId, forKey: "userId")
            mapping.setValue(normalized, forKey: "keyword")
            mapping.setValue(categoryRaw, forKey: "categoryRaw")
            mapping.setValue(Date(), forKey: "createdAt")
        }

        try context.save()
    }

    static func normalizeKeyword(_ input: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(.whitespacesAndNewlines)
        let lowered = input.lowercased()
        let stripped = lowered
            .components(separatedBy: allowed.inverted)
            .joined(separator: " ")

        return stripped
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static func fetchCategoryMappings(userId: UUID, in context: NSManagedObjectContext) throws -> [CategoryMappingModel] {
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.mapping)
        request.predicate = NSPredicate(format: "userId == %@", userId as CVarArg)
        request.sortDescriptors = [NSSortDescriptor(key: "keyword", ascending: true)]

        let rows = try context.fetch(request)
        return rows.compactMap { row in
            guard
                let id = row.value(forKey: "id") as? UUID,
                let mappingUserId = row.value(forKey: "userId") as? UUID,
                let keyword = row.value(forKey: "keyword") as? String,
                let categoryRaw = row.value(forKey: "categoryRaw") as? String,
                let createdAt = row.value(forKey: "createdAt") as? Date
            else {
                return nil
            }

            return CategoryMappingModel(
                id: id,
                userId: mappingUserId,
                keyword: keyword,
                categoryRaw: categoryRaw,
                createdAt: createdAt
            )
        }
    }

    static func deleteCategoryMapping(mappingId: UUID, in context: NSManagedObjectContext) throws {
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.mapping)
        request.predicate = NSPredicate(format: "id == %@", mappingId as CVarArg)
        request.fetchLimit = 1

        if let row = try context.fetch(request).first {
            context.delete(row)
            try context.save()
        }
    }

    static func upsertCategoryMapping(keyword: String, category: ExpenseCategory, userId: UUID, in context: NSManagedObjectContext) throws {
        try saveCategoryLearningRaw(keyword: keyword, categoryRaw: category.rawValue, userId: userId, in: context)
    }

    static func upsertCategoryMapping(keyword: String, categoryRaw: String, userId: UUID, in context: NSManagedObjectContext) throws {
        try saveCategoryLearningRaw(keyword: keyword, categoryRaw: categoryRaw, userId: userId, in: context)
    }

    static func deleteCategoryMappings(for categoryRaw: String, userId: UUID, in context: NSManagedObjectContext) throws {
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.mapping)
        request.predicate = NSPredicate(format: "userId == %@ AND categoryRaw == %@", userId as CVarArg, categoryRaw)

        let rows = try context.fetch(request)
        rows.forEach(context.delete)
        try context.save()
    }

    static func resetCategoryMappingsToDefaults(userId: UUID, in context: NSManagedObjectContext) throws {
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.mapping)
        fetchRequest.predicate = NSPredicate(format: "userId == %@", userId as CVarArg)
        let existing = try context.fetch(fetchRequest)
        existing.forEach(context.delete)

        for (category, keywords) in CategorizationService.defaultKeywordMap {
            for keyword in keywords {
                let mapping = NSEntityDescription.insertNewObject(forEntityName: Entity.mapping, into: context)
                mapping.setValue(UUID(), forKey: "id")
                mapping.setValue(userId, forKey: "userId")
                mapping.setValue(normalizeKeyword(keyword), forKey: "keyword")
                mapping.setValue(category.rawValue, forKey: "categoryRaw")
                mapping.setValue(Date(), forKey: "createdAt")
            }
        }

        try context.save()
    }

    static func fetchBudgets(userId: UUID, in context: NSManagedObjectContext) throws -> [BudgetModel] {
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.budget)
        request.predicate = NSPredicate(format: "userId == %@", userId as CVarArg)
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]

        let rows = try context.fetch(request)
        return rows.compactMap { row in
            guard
                let id = row.value(forKey: "id") as? UUID,
                let budgetUserId = row.value(forKey: "userId") as? UUID,
                let limitAmount = row.value(forKey: "limitAmount") as? Double,
                let periodRaw = row.value(forKey: "periodRaw") as? String,
                let createdAt = row.value(forKey: "createdAt") as? Date
            else {
                return nil
            }

            let categoryRaw = row.value(forKey: "categoryRaw") as? String
            return BudgetModel(
                id: id,
                userId: budgetUserId,
                categoryRaw: categoryRaw,
                limitAmount: limitAmount,
                periodRaw: periodRaw,
                createdAt: createdAt
            )
        }
    }

    static func upsertBudget(
        userId: UUID,
        categoryRaw: String?,
        limitAmount: Double,
        periodRaw: String,
        in context: NSManagedObjectContext
    ) throws {
        guard limitAmount > 0 else { return }

        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.budget)
        if let categoryRaw {
            request.predicate = NSPredicate(
                format: "userId == %@ AND periodRaw == %@ AND categoryRaw == %@",
                userId as CVarArg,
                periodRaw,
                categoryRaw
            )
        } else {
            request.predicate = NSPredicate(
                format: "userId == %@ AND periodRaw == %@ AND categoryRaw == nil",
                userId as CVarArg,
                periodRaw
            )
        }
        request.fetchLimit = 1

        if let row = try context.fetch(request).first {
            row.setValue(limitAmount, forKey: "limitAmount")
            row.setValue(Date(), forKey: "createdAt")
        } else {
            let budget = NSEntityDescription.insertNewObject(forEntityName: Entity.budget, into: context)
            budget.setValue(UUID(), forKey: "id")
            budget.setValue(userId, forKey: "userId")
            budget.setValue(categoryRaw, forKey: "categoryRaw")
            budget.setValue(limitAmount, forKey: "limitAmount")
            budget.setValue(periodRaw, forKey: "periodRaw")
            budget.setValue(Date(), forKey: "createdAt")
        }

        try context.save()
    }

    static func deleteBudget(budgetId: UUID, in context: NSManagedObjectContext) throws {
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.budget)
        request.predicate = NSPredicate(format: "id == %@", budgetId as CVarArg)
        request.fetchLimit = 1

        if let row = try context.fetch(request).first {
            context.delete(row)
            try context.save()
        }
    }

    static func budgetStatuses(userId: UUID, in context: NSManagedObjectContext) throws -> [BudgetStatusModel] {
        let budgets = try fetchBudgets(userId: userId, in: context)
        guard !budgets.isEmpty else { return [] }

        let expenses = try fetchExpenses(userId: userId, in: context)
        let now = Date()
        let calendar = Calendar.current

        return budgets.map { budget in
            let period = BudgetPeriod(rawValue: budget.periodRaw) ?? .monthly
            let periodStart = startDate(for: period, now: now, calendar: calendar)

            let relevant = expenses.filter { expense in
                guard expense.date >= periodStart else { return false }
                if let categoryRaw = budget.categoryRaw {
                    return expense.categoryRaw == categoryRaw
                }
                return true
            }

            let spent = relevant.reduce(0) { $0 + $1.amount }
            return BudgetStatusModel(budget: budget, spent: spent)
        }
        .sorted { lhs, rhs in
            if lhs.isExceeded != rhs.isExceeded {
                return lhs.isExceeded && !rhs.isExceeded
            }
            return lhs.progress > rhs.progress
        }
    }

    private static func startDate(for period: BudgetPeriod, now: Date, calendar: Calendar) -> Date {
        switch period {
        case .weekly:
            return calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        case .monthly:
            return calendar.dateInterval(of: .month, for: now)?.start ?? now
        }
    }

    static func totalSpentToday(userId: UUID, in context: NSManagedObjectContext) throws -> Double {
        let expenses = try fetchExpenses(userId: userId, in: context)
        let today = Date()
        return expenses
            .filter { Calendar.current.isDate($0.date, inSameDayAs: today) }
            .reduce(0) { $0 + $1.amount }
    }
}
