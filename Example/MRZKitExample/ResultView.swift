import MRZKit
import SwiftUI

/// Shows the fields read from a document's MRZ.
struct ResultView: View {
    let result: MRZResult
    /// The picture showed a reflection on the MRZ (worth saying when the checks failed).
    var glareOnMRZ = false

    var body: some View {
        List {
            Section {
                Label(
                    result.isValid ? "All checks passed" : "Some checks failed — verify the data",
                    systemImage: result.isValid ? "checkmark.seal.fill" : "exclamationmark.triangle.fill"
                )
                .foregroundStyle(result.isValid ? .green : .orange)
                .font(.subheadline.weight(.semibold))
                if glareOnMRZ {
                    Label("Glare on the machine readable zone — tilt the document and scan again", systemImage: "sun.max.trianglebadge.exclamationmark")
                        .foregroundStyle(.orange)
                        .font(.subheadline.weight(.semibold))
                }
                if !result.hasWellFormedNames {
                    Label("The name line was hard to read — check the names", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .font(.subheadline.weight(.semibold))
                }
            }

            Section("Holder") {
                row("Surname", result.surname)
                row("Given names", result.givenNames)
                row("Nationality", result.nationality)
                row("Date of birth", format(result.birthDate))
                row("Sex", result.sex.rawValue)
            }

            Section("Document") {
                row("Type", result.documentType)
                row("Format", result.format.rawValue)
                row("Number", result.documentNumber, monospaced: true)
                row("Issuing country", result.issuingCountry)
                if result.format != .frenchID {
                    LabeledContent("Date of expiry") {
                        HStack(spacing: 6) {
                            if isExpired {
                                Text("Expired")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.red.opacity(0.15), in: Capsule())
                                    .foregroundStyle(.red)
                            }
                            Text(result.hasNoExpiry ? "No expiry" : format(result.expiryDate))
                        }
                    }
                }
                if !result.optionalData.isEmpty {
                    row(result.format == .frenchID ? "Issuing office" : "Optional data", result.optionalData, monospaced: true)
                }
                if !result.optionalData2.isEmpty {
                    row("Optional data 2", result.optionalData2, monospaced: true)
                }
            }

            Section("Checks") {
                ForEach(result.checks) { check in
                    LabeledContent(check.kind.rawValue) {
                        Image(systemName: check.isValid ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(check.isValid ? .green : .red)
                            .accessibilityLabel(check.isValid ? "Valid" : "Invalid")
                    }
                }
            }

            Section("Machine readable zone") {
                Text(result.rawLines.joined(separator: "\n"))
                    .font(.system(size: 13, design: .monospaced))
                    .minimumScaleFactor(0.5)
                    .lineLimit(result.rawLines.count)
                    .textSelection(.enabled)
            }
        }
    }

    private var isExpired: Bool {
        guard let date = result.expiryDate?.date else { return false }
        return date < Calendar.current.startOfDay(for: Date())
    }

    private func row(_ title: String, _ value: String, monospaced: Bool = false) -> some View {
        LabeledContent(title) {
            Text(value.isEmpty ? "—" : value)
                .font(monospaced ? .body.monospaced() : .body)
                .textSelection(.enabled)
        }
    }

    private func format(_ date: MRZDate?) -> String {
        guard let value = date?.date else { return "—" }
        var style = Date.FormatStyle(date: .long, time: .omitted)
        style.timeZone = TimeZone(identifier: "UTC")!
        return value.formatted(style)
    }
}
