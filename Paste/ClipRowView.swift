import SwiftUI

struct ClipRowView: View {
    let clip: Clip
    let onCopy: () -> Void
    let onDelete: () -> Void
    let onPin: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: clip.type.icon)
                .foregroundColor(iconColor)
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 2) {
                Text(clip.content)
                    .lineLimit(2)
                    .font(.system(size: 12, design: clip.type == .code ? .monospaced : .default))
                    .foregroundColor(.primary)

                Text(clip.createdAt, style: .relative)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if clip.pinned && !isHovered {
                Image(systemName: "pin.fill")
                    .foregroundColor(.yellow)
                    .font(.caption)
            }

            if isHovered {
                HStack(spacing: 6) {
                    Button(action: onPin) {
                        Image(systemName: clip.pinned ? "pin.fill" : "pin")
                            .foregroundColor(clip.pinned ? .yellow : .secondary)
                    }
                    .buttonStyle(.plain)
                    .help(clip.pinned ? "Unpin" : "Pin")

                    Button(action: onCopy) {
                        Image(systemName: "doc.on.doc")
                            .foregroundColor(.accentColor)
                    }
                    .buttonStyle(.plain)
                    .help("Copy")

                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .foregroundColor(.red)
                    }
                    .buttonStyle(.plain)
                    .help("Delete")
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isHovered ? Color(.selectedContentBackgroundColor).opacity(0.3) : Color.clear)
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { onCopy() }
    }

    var iconColor: Color {
        switch clip.type {
        case .text: return .blue
        case .url: return .green
        case .code: return .orange
        }
    }
}
