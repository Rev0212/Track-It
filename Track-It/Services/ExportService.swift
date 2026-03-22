import Foundation
import UIKit

enum ExportService {
    static func buildCSVFile(expenses: [ExpenseModel], profileName: String, profileId: UUID?) throws -> URL {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        let exportDateFormatter = DateFormatter()
        exportDateFormatter.dateFormat = "yyyyMMdd_HHmmss"

        var rows: [String] = []
        rows.append("Date,Category,Description,Amount")

        for expense in expenses {
            let date = dateFormatter.string(from: expense.date)
            let category = csvEscape(CategoryCatalog.displayName(for: expense.categoryRaw, profileId: profileId))
            let description = csvEscape(expense.descriptionText)
            let amount = String(format: "%.2f", expense.amount)
            rows.append("\(date),\(category),\(description),\(amount)")
        }

        let total = expenses.reduce(0) { $0 + $1.amount }
        rows.append("Total,,,\(String(format: "%.2f", total))")

        let content = rows.joined(separator: "\n")
        let fileName = "TrackIt_\(safeFileName(profileName))_\(exportDateFormatter.string(from: Date())).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    static func buildPDFFile(expenses: [ExpenseModel], profileName: String, profileId: UUID?) throws -> URL {
        let exportDateFormatter = DateFormatter()
        exportDateFormatter.dateFormat = "yyyyMMdd_HHmmss"

        let displayDateFormatter = DateFormatter()
        displayDateFormatter.dateStyle = .medium

        let fileName = "TrackIt_\(safeFileName(profileName))_\(exportDateFormatter.string(from: Date())).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)

        let pageRect = CGRect(x: 0, y: 0, width: 595, height: 842)
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        try renderer.writePDF(to: url) { context in
            context.beginPage()

            let margin: CGFloat = 36
            var currentY: CGFloat = margin

            let title = "Track-It Expense Report"
            let subtitle = "Profile: \(profileName)"
            let generated = "Generated: \(displayDateFormatter.string(from: Date()))"

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 24, weight: .bold)
            ]
            let subtitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 13, weight: .regular),
                .foregroundColor: UIColor.secondaryLabel
            ]

            title.draw(at: CGPoint(x: margin, y: currentY), withAttributes: titleAttrs)
            currentY += 34
            subtitle.draw(at: CGPoint(x: margin, y: currentY), withAttributes: subtitleAttrs)
            currentY += 20
            generated.draw(at: CGPoint(x: margin, y: currentY), withAttributes: subtitleAttrs)
            currentY += 28

            let headerAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12, weight: .semibold)
            ]
            let rowAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11, weight: .regular)
            ]

            drawRow(
                date: "Date",
                category: "Category",
                description: "Description",
                amount: "Amount",
                y: currentY,
                margin: margin,
                attributes: headerAttrs
            )
            currentY += 20

            let linePath = UIBezierPath()
            linePath.move(to: CGPoint(x: margin, y: currentY))
            linePath.addLine(to: CGPoint(x: pageRect.width - margin, y: currentY))
            UIColor.systemGray3.setStroke()
            linePath.lineWidth = 0.8
            linePath.stroke()
            currentY += 12

            for expense in expenses {
                if currentY > pageRect.height - 80 {
                    context.beginPage()
                    currentY = margin
                }

                drawRow(
                    date: displayDateFormatter.string(from: expense.date),
                    category: CategoryCatalog.displayName(for: expense.categoryRaw, profileId: profileId),
                    description: expense.descriptionText,
                    amount: String(format: "%.2f", expense.amount),
                    y: currentY,
                    margin: margin,
                    attributes: rowAttrs
                )
                currentY += 18
            }

            currentY += 8
            let total = expenses.reduce(0) { $0 + $1.amount }
            let totalText = "Total: \(String(format: "%.2f", total))"
            totalText.draw(at: CGPoint(x: margin, y: currentY), withAttributes: headerAttrs)
        }

        return url
    }

    private static func drawRow(
        date: String,
        category: String,
        description: String,
        amount: String,
        y: CGFloat,
        margin: CGFloat,
        attributes: [NSAttributedString.Key: Any]
    ) {
        let dateX = margin
        let categoryX = margin + 95
        let descriptionX = margin + 205
        let amountX = margin + 460

        (date as NSString).draw(in: CGRect(x: dateX, y: y, width: 90, height: 16), withAttributes: attributes)
        (category as NSString).draw(in: CGRect(x: categoryX, y: y, width: 105, height: 16), withAttributes: attributes)
        (description as NSString).draw(in: CGRect(x: descriptionX, y: y, width: 245, height: 16), withAttributes: attributes)
        (amount as NSString).draw(in: CGRect(x: amountX, y: y, width: 90, height: 16), withAttributes: attributes)
    }

    private static func csvEscape(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }

    private static func safeFileName(_ value: String) -> String {
        let invalid = CharacterSet.alphanumerics.union(.init(charactersIn: "-_" )).inverted
        let cleaned = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: invalid)
            .joined(separator: "_")
        return cleaned.isEmpty ? "Profile" : cleaned
    }
}