import Foundation

struct VoiceExpenseParserResult {
    let amount: Double?
    let description: String
}

struct VoiceExpenseParser {
    func parse(_ phrase: String) -> VoiceExpenseParserResult {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return VoiceExpenseParserResult(amount: nil, description: "")
        }

        let lower = trimmed.lowercased()
        let amount = extractAmount(from: lower)
        let description = extractDescription(from: lower)

        return VoiceExpenseParserResult(amount: amount, description: description)
    }

    private func extractAmount(from input: String) -> Double? {
        let pattern = "([0-9]{1,3}(?:,[0-9]{2,3})*(?:\\.[0-9]{1,2})?|[0-9]+(?:\\.[0-9]{1,2})?)"
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return extractAmountFromNumberWords(input)
        }

        let range = NSRange(input.startIndex..<input.endIndex, in: input)
        guard let match = regex.firstMatch(in: input, options: [], range: range),
              let amountRange = Range(match.range(at: 1), in: input) else {
            return extractAmountFromNumberWords(input)
        }

        let rawNumeric = String(input[amountRange])
        let hasGroupingSeparator = rawNumeric.contains(",")
        let cleanedNumeric = rawNumeric.replacingOccurrences(of: ",", with: "")

        if let numeric = Double(cleanedNumeric) {
            return applyScaleIfPresent(
                baseAmount: numeric,
                hasGroupingSeparator: hasGroupingSeparator,
                input: input,
                matchRange: match.range
            )
        }

        return extractAmountFromNumberWords(input)
    }

    private func applyScaleIfPresent(
        baseAmount: Double,
        hasGroupingSeparator: Bool,
        input: String,
        matchRange: NSRange
    ) -> Double {
        let trailingStart = input.index(input.startIndex, offsetBy: matchRange.location + matchRange.length)
        let trailing = String(input[trailingStart...])
        let tokens = trailing
            .split(separator: " ")
            .map { normalizeWord(String($0)) }
            .filter { !$0.isEmpty }

        guard !tokens.isEmpty else { return baseAmount }

        let currencyTokens: Set<String> = ["rs", "rupee", "rupees", "inr"]
        let scales: [String: Double] = ["thousand": 1_000, "lakh": 100_000, "million": 1_000_000, "crore": 10_000_000]

        let first = tokens[0]
        if let scale = scales[first], shouldApplyScale(baseAmount: baseAmount, scale: scale, hasGroupingSeparator: hasGroupingSeparator) {
            return baseAmount * scale
        }

        if currencyTokens.contains(first), tokens.count > 1 {
            let second = tokens[1]
            if let scale = scales[second], shouldApplyScale(baseAmount: baseAmount, scale: scale, hasGroupingSeparator: hasGroupingSeparator) {
                return baseAmount * scale
            }
        }

        return baseAmount
    }

    private func shouldApplyScale(baseAmount: Double, scale: Double, hasGroupingSeparator: Bool) -> Bool {
        if hasGroupingSeparator && baseAmount >= scale {
            // Prevent over-scaling noisy transcripts like "15,000 thousand".
            return false
        }

        return baseAmount < scale
    }

    private func extractAmountFromNumberWords(_ input: String) -> Double? {
        let normalized = input
            .replacingOccurrences(of: "-", with: " ")
            .lowercased()

        let tokens = normalized
            .split(separator: " ")
            .map { normalizeWord(String($0)) }
            .filter { !$0.isEmpty }

        guard !tokens.isEmpty else { return nil }

        let currencyTokens: Set<String> = ["rs", "rupee", "rupees", "inr"]
        let stopTokens: Set<String> = ["for", "on", "at", "to", "towards"]

        if let currencyIndex = tokens.firstIndex(where: { currencyTokens.contains($0) }) {
            var amountTokens: [String] = []
            var i = currencyIndex + 1
            while i < tokens.count {
                let token = tokens[i]
                if stopTokens.contains(token) { break }
                if isNumberWord(token) {
                    amountTokens.append(token)
                } else if !amountTokens.isEmpty {
                    break
                }
                i += 1
            }

            if let amount = parseNumberWords(amountTokens) {
                return amount
            }
        }

        var currentRun: [String] = []
        for token in tokens {
            if isNumberWord(token) {
                currentRun.append(token)
            } else {
                if let amount = parseNumberWords(currentRun) {
                    return amount
                }
                currentRun = []
            }
        }

        return parseNumberWords(currentRun)
    }

    private func extractDescription(from input: String) -> String {
        // Prefer phrase tail after connectors like "on"/"for" for natural inputs.
        if let rangedDescription = extractTailDescription(from: input) {
            return rangedDescription
        }

        let tokensToTrim: Set<String> = [
            "spent", "paid", "add", "for", "on", "rs", "rupees", "rupee", "inr",
            "i", "im", "i'm", "my", "just", "a", "an", "the"
        ]

        let words = input.split(separator: " ").map(String.init)
        let filtered = words.compactMap { originalWord -> String? in
            let cleaned = normalizeWord(originalWord)
            guard !cleaned.isEmpty else { return nil }
            guard !tokensToTrim.contains(cleaned) else { return nil }
            guard !containsDigit(cleaned) else { return nil }
            return cleaned
        }

        return filtered.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func extractTailDescription(from input: String) -> String? {
        let pattern = "(?:for|on)\\s+(.+)$"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }

        let range = NSRange(input.startIndex..<input.endIndex, in: input)
        guard
            let match = regex.firstMatch(in: input, options: [], range: range),
            let tailRange = Range(match.range(at: 1), in: input)
        else {
            return nil
        }

        let tail = String(input[tailRange])
        let cleaned = tail
            .split(separator: " ")
            .map(String.init)
            .compactMap { word -> String? in
                let normalized = normalizeWord(word)
                guard !normalized.isEmpty else { return nil }
                guard !containsDigit(normalized) else { return nil }
                return normalized
            }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return cleaned.isEmpty ? nil : cleaned
    }

    private func normalizeWord(_ word: String) -> String {
        var cleaned = word.lowercased()
        cleaned = cleaned.replacingOccurrences(of: "₹", with: "")
        cleaned = cleaned.replacingOccurrences(of: "$", with: "")
        cleaned = cleaned.replacingOccurrences(of: ",", with: "")
        cleaned = cleaned.replacingOccurrences(of: ".", with: "")
        cleaned = cleaned.replacingOccurrences(of: ":", with: "")
        cleaned = cleaned.replacingOccurrences(of: ";", with: "")
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func containsDigit(_ text: String) -> Bool {
        text.rangeOfCharacter(from: .decimalDigits) != nil
    }

    private func isNumberWord(_ token: String) -> Bool {
        let allNumberWords: Set<String> = [
            "zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine",
            "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen",
            "eighteen", "nineteen", "twenty", "thirty", "forty", "fifty", "sixty", "seventy",
            "eighty", "ninety", "hundred", "thousand", "lakh", "million", "crore", "and", "point"
        ]
        return allNumberWords.contains(token)
    }

    private func parseNumberWords(_ tokens: [String]) -> Double? {
        guard !tokens.isEmpty else { return nil }

        let units: [String: Double] = [
            "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5,
            "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11,
            "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16,
            "seventeen": 17, "eighteen": 18, "nineteen": 19
        ]
        let tens: [String: Double] = [
            "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50,
            "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90
        ]
        let largeScales: [String: Double] = ["thousand": 1_000, "lakh": 100_000, "million": 1_000_000, "crore": 10_000_000]

        var total: Double = 0
        var current: Double = 0
        var hasParsedAny = false
        var isAfterDecimalPoint = false
        var decimalMultiplier: Double = 0.1

        for token in tokens {
            if token == "and" { continue }

            if token == "point" {
                isAfterDecimalPoint = true
                continue
            }

            if isAfterDecimalPoint {
                if let value = units[token] {
                    total += value * decimalMultiplier
                    decimalMultiplier *= 0.1
                    hasParsedAny = true
                }
                continue
            }

            if let value = units[token] {
                current += value
                hasParsedAny = true
                continue
            }

            if let value = tens[token] {
                current += value
                hasParsedAny = true
                continue
            }

            if token == "hundred" {
                if current == 0 { current = 1 }
                current *= 100
                hasParsedAny = true
                continue
            }

            if let scale = largeScales[token] {
                if current == 0 { current = 1 }
                total += current * scale
                current = 0
                hasParsedAny = true
            }
        }

        let result = total + current
        return hasParsedAny ? result : nil
    }
}
