import SwiftUI
import AppKit

struct AppIconView: View {
    let bundleId: String

    var icon: NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    var body: some View {
        if let icon {
            Image(nsImage: icon)
                .resizable()
                .frame(width: 18, height: 18)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }
}

struct ClipCardView: View {
    let clip: Clip
    let onCopy: () -> Void
    let onDelete: () -> Void
    let onPin: () -> Void
    var pinboards: [Pinboard] = []
    var showPinIndicator: Bool = true
    var currentPinboard: Pinboard? = nil
    var onUnassign: (() -> Void)? = nil

    @State private var isHovered = false

    func timeAgo(_ date: Date) -> String {
        let seconds = Date().timeIntervalSince(date)
        let minutes = Int(seconds / 60)
        let hours = Int(seconds / 3600)
        let days = Int(seconds / 86400)
        if minutes < 1 { return "just now" }
        if hours < 1 { return "\(minutes)m" }
        if days < 1 { return "\(hours)h" }
        return "\(days)d"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Header
            HStack(spacing: 4) {
                Image(systemName: clip.type.icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.35))
                Text(timeAgo(clip.createdAt))
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Spacer()
                if clip.pinned && showPinIndicator {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.yellow)
                }
                if let bundleId = clip.sourceApp {
                    AppIconView(bundleId: bundleId)
                }
            }

            // Content
            Text(clip.content)
                .font(.system(size: 14, design: clip.type == .code ? .monospaced : .default))
                .foregroundColor(Color.white.opacity(0.85))
                .lineLimit(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(12)
        .frame(width: 200, height: 140)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.white.opacity(isHovered ? 0.13 : 0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(
                    isHovered ? Color.accentColor : Color.white.opacity(0.1),
                    lineWidth: isHovered ? 2 : 1
                )
        )
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { onCopy() }
        .contextMenu {
            Button {
                onCopy()
            } label: {
                Label("Paste to Finder", systemImage: "arrow.right.to.line")
            }

            Button {
                onCopy()
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
            }

            Divider()

            Button {
                onPin()
            } label: {
                Label(clip.pinned ? "Unpin" : "Pin", systemImage: clip.pinned ? "pin.slash" : "pin")
            }

            Divider()
            if pinboards.isEmpty {
                Text("No categories yet — create one with +")
                    .foregroundColor(.secondary)
            } else {
                Menu {
                    ForEach(pinboards) { board in
                        Button {
                            Task {
                                do {
                                    try await SupabaseManager.shared.addClipToPinboard(clipId: clip.id, pinboardId: board.id)
                                    print("✅ Added clip to \(board.name)")
                                } catch {
                                    print("❌ Failed to add clip: \(error)")
                                }
                            }
                        } label: {
                            Label(board.name, systemImage: "folder")
                        }
                    }
                } label: {
                    Label("Assign to Category", systemImage: "folder.badge.plus")
                }
            }

            if let pinboard = currentPinboard {
                Divider()
                Button {
                    Task {
                        try? await SupabaseManager.shared.removeClipFromPinboard(clipId: clip.id, pinboardId: pinboard.id)
                        onUnassign?()
                    }
                } label: {
                    Label("Remove from \"\(pinboard.name)\"", systemImage: "folder.badge.minus")
                }
            }

            Divider()

            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
