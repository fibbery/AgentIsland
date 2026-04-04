import SwiftUI

struct CodeDiffView: View {
    let filePath: String
    let diffLines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // File path header
            HStack(spacing: 6) {
                Image(systemName: "doc.text")
                    .font(.system(size: 10))
                    .foregroundColor(TerminalColors.secondaryText)
                Text(filePath)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.06))

            // Diff lines
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(diffLines.enumerated()), id: \.offset) { _, line in
                    diffLineView(line)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
        }
        .background(Color.black.opacity(0.4))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func diffLineView(_ line: String) -> some View {
        let (color, bgColor) = lineColors(for: line)
        Text(line)
            .font(.system(size: 11, design: .monospaced))
            .foregroundColor(color)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 1)
            .padding(.horizontal, 4)
            .background(bgColor)
    }

    private func lineColors(for line: String) -> (Color, Color) {
        if line.hasPrefix("+") {
            return (TerminalColors.green, TerminalColors.green.opacity(0.1))
        } else if line.hasPrefix("-") {
            return (TerminalColors.red, TerminalColors.red.opacity(0.1))
        } else {
            return (TerminalColors.dimmedText, Color.clear)
        }
    }
}
