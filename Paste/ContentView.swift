import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var monitor: ClipboardMonitor
    @ObservedObject var supabase = SupabaseManager.shared
    @State private var clips: [Clip] = []
    @State private var pinboards: [Pinboard] = []
    @State private var searchText = ""
    @State private var selectedTab = 0
    @State private var isLoading = false
    @State private var searchExpanded = false
    @FocusState private var searchFocused: Bool
    @State private var renamingId: UUID? = nil
    @State private var renameText: String = ""
    @FocusState private var renameFocused: Bool
    @State private var scrollIndex: Int = 0
    @State private var selectedSourceApp: String? = nil
    @State private var displayedClips: [Clip] = []

    var sourceApps: [(bundleId: String, name: String)] {
        var seen = Set<String>()
        var result: [(String, String)] = []
        for clip in clips {
            guard let id = clip.sourceApp, !seen.contains(id) else { continue }
            seen.insert(id)
            result.append((id, clip.sourceAppName ?? id))
        }
        return result
    }

    func applyFilter() {
        if let filter = selectedSourceApp {
            displayedClips = clips.filter { $0.sourceApp == filter }
        } else {
            displayedClips = clips
        }
        scrollIndex = 0
    }

    let pinboardColors: [(name: String, color: Color)] = [
        ("red", .red), ("orange", .orange), ("yellow", .yellow),
        ("green", .green), ("blue", .blue), ("purple", .purple),
        ("pink", .pink), ("gray", .gray)
    ]

    var body: some View {
        ZStack {
            VisualEffectBlur()
            VStack(spacing: 0) {
                topBar
                Divider().opacity(0.15)
                if selectedTab == 0 && !sourceApps.isEmpty {
                    appFilterBar
                    Divider().opacity(0.1)
                }
                cardsScrollView
            }
        }
        .task {
            await loadPinboards()
            await loadClips()
        }
        .task {
            while true {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                await loadClips()
            }
        }
        .onChange(of: selectedTab) { newTab in
            selectedSourceApp = nil
            Task { await loadClips(tab: newTab) }
        }
        .onChange(of: selectedSourceApp) { _ in
            applyFilter()
        }
    }

    // MARK: - Top Bar

    var topBar: some View {
        ZStack {
            // Centered: search + separator + tabs + add
            HStack(spacing: 0) {
                searchBar

                Rectangle()
                    .fill(Color.white.opacity(0.15))
                    .frame(width: 1, height: 16)
                    .padding(.horizontal, 12)

                HStack(spacing: 4) {
                    tabButton(title: "Clipboard", icon: "clipboard", index: 0)
                    tabButton(title: "Saved", icon: "pin", index: 1)

                    ForEach(Array(pinboards.enumerated()), id: \.element.id) { i, board in
                        pinboardTabView(board: board, index: 2 + i)
                    }

                    Button {
                        Task {
                            do {
                                let board = try await supabase.createPinboard(name: "Untitled")
                                let boards = await loadPinboards()
                                let idx = boards.firstIndex(where: { $0.id == board.id }) ?? boards.count - 1
                                selectedTab = 2 + idx
                                makeKeyForTyping()
                                renameText = ""
                                renamingId = board.id
                            } catch {
                                print("❌ Failed to create pinboard: \(error)")
                            }
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                            .frame(width: 24, height: 24)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            // Profile icon pinned to right
            HStack {
                Spacer()
                Button {
                    Task { try? await supabase.signOut() }
                } label: {
                    Image(systemName: "person.circle")
                        .foregroundColor(.secondary)
                        .font(.system(size: 16))
                }
                .buttonStyle(.plain)
                .padding(.trailing, 16)
            }
        }
        .padding(.vertical, 8)
    }

    var searchBar: some View {
        HStack(spacing: 6) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    searchExpanded.toggle()
                    if !searchExpanded { searchText = "" }
                }
                if searchExpanded { searchFocused = true }
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(searchExpanded ? .white : .secondary)
            }
            .buttonStyle(.plain)

            if searchExpanded {
                TextField("Search", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .frame(width: 140)
                    .focused($searchFocused)
                    .onChange(of: searchText) { Task { await loadClips() } }

                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, searchExpanded ? 8 : 2)
        .padding(.vertical, 5)
        .background(Color.white.opacity(searchExpanded ? 0.08 : 0))
        .cornerRadius(7)
        .animation(.easeInOut(duration: 0.2), value: searchExpanded)
    }

    // MARK: - App Filter Bar

    var appFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                // All chip
                Button {
                    selectedSourceApp = nil
                    applyFilter()
                } label: {
                    Text("All")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(selectedSourceApp == nil ? .white : .secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(selectedSourceApp == nil ? 0.15 : 0.06))
                        .cornerRadius(5)
                }
                .buttonStyle(.plain)

                ForEach(sourceApps, id: \.bundleId) { app in
                    let isSelected = selectedSourceApp == app.bundleId
                    Button {
                        selectedSourceApp = isSelected ? nil : app.bundleId
                        applyFilter()
                    } label: {
                        HStack(spacing: 5) {
                            AppIconView(bundleId: app.bundleId)
                            Text(app.name)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(isSelected ? .white : .secondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(isSelected ? 0.15 : 0.06))
                        .cornerRadius(5)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 52)
            .padding(.vertical, 6)
        }
    }

    // MARK: - Tab Buttons

    func tabButton(title: String, icon: String, index: Int) -> some View {
        Button {
            selectedTab = index
            Task { await loadClips(tab: index) }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 11))
                Text(title).font(.system(size: 12, weight: .medium))
            }
            .foregroundColor(selectedTab == index ? .white : .secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(selectedTab == index ? Color.white.opacity(0.14) : Color.clear)
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }

    func pinboardColor(_ name: String?) -> Color {
        guard let name else { return .red }
        return pinboardColors.first(where: { $0.name == name })?.color ?? .red
    }

    func colorCircleImage(_ color: Color) -> NSImage {
        let nsColor = NSColor(color)
        let size: CGFloat = 14
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            nsColor.setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1)).fill()
            return true
        }
        image.isTemplate = false
        return image
    }

    func makeKeyForTyping() {
        (NSApp.delegate as? AppDelegate)?.makePanelKey()
    }

    @ViewBuilder
    func pinboardTabView(board: Pinboard, index: Int) -> some View {
        let isSelected = selectedTab == index
        let isRenaming = renamingId == board.id

        HStack(spacing: 5) {
            Circle()
                .fill(pinboardColor(board.color))
                .frame(width: 8, height: 8)

            if isRenaming {
                FocusableTextField(
                    placeholder: "Name",
                    text: $renameText,
                    isFocused: isRenaming,
                    onSubmit: { commitRename(board: board) },
                    onEscape: { cancelRename(board: board) }
                )
                .frame(width: 80, height: 18)
            } else {
                Text(board.name)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(isSelected ? .white : .secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(isSelected ? Color.white.opacity(0.14) : Color.clear)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(isSelected ? Color.accentColor.opacity(0.5) : Color.clear, lineWidth: 1.5)
        )
        .cornerRadius(6)
        .contentShape(Rectangle())
        .gesture(
            TapGesture(count: 2).onEnded {
                makeKeyForTyping()
                renameText = board.name
                selectedTab = index
                renamingId = board.id
            }
            .exclusively(before: TapGesture(count: 1).onEnded {
                renamingId = nil
                selectedTab = index
                Task { await loadClips(tab: index) }
            })
        )
        .contextMenu {
            Button {
                makeKeyForTyping()
                renameText = board.name
                selectedTab = index
                renamingId = board.id
            } label: {
                Label("Rename", systemImage: "pencil")
            }

            Menu {
                ForEach(pinboardColors, id: \.name) { item in
                    Button {
                        Task {
                            do {
                                try await supabase.updatePinboardColor(id: board.id, color: item.name)
                                await loadPinboards()
                            } catch {
                                print("❌ Color update failed: \(error)")
                            }
                        }
                    } label: {
                        Label {
                            Text(item.name.capitalized)
                        } icon: {
                            Image(nsImage: colorCircleImage(item.color))
                        }
                    }
                }
            } label: {
                Label("Change Color", systemImage: "paintpalette")
            }

            Divider()

            Button(role: .destructive) {
                Task {
                    try? await supabase.deletePinboard(id: board.id)
                    await loadPinboards()
                    if selectedTab >= index { selectedTab = 0 }
                    await loadClips()
                }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    func commitRename(board: Pinboard) {
        let name = renameText.trimmingCharacters(in: .whitespaces)
        renamingId = nil
        Task {
            try? await supabase.renamePinboard(id: board.id, name: name.isEmpty ? board.name : name)
            await loadPinboards()
        }
    }

    func cancelRename(board: Pinboard) {
        // If it was a new untitled board with no name typed, delete it
        if renameText.isEmpty && board.name == "Untitled" {
            Task {
                try? await supabase.deletePinboard(id: board.id)
                await loadPinboards()
                selectedTab = 0
                await loadClips()
            }
        }
        renamingId = nil
    }

    // MARK: - Cards

    var cardsScrollView: some View {
        HStack(spacing: 0) {
            arrowButton(systemImage: "chevron.left", enabled: scrollIndex > 0) {
                scrollIndex = max(0, scrollIndex - 3)
            }

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 8) {
                        if isLoading && clips.isEmpty {
                            ProgressView().frame(width: 200, height: 140)
                        } else if displayedClips.isEmpty {
                            Text(clips.isEmpty ? "Copy something to get started" : "No results for this app")
                                .foregroundColor(.secondary)
                                .font(.system(size: 13))
                                .frame(width: 300, height: 140)
                        } else {
                            ForEach(Array(displayedClips.enumerated()), id: \.element.id) { index, clip in
                                ClipCardView(
                                    clip: clip,
                                    onCopy: { monitor.copyToClipboard(clip.content) },
                                    onDelete: {
                                        Task {
                                            try? await supabase.deleteClip(id: clip.id)
                                            await loadClips()
                                        }
                                    },
                                    onPin: {
                                        Task {
                                            try? await supabase.togglePin(clip: clip)
                                            await loadClips()
                                        }
                                    },
                                    pinboards: pinboards,
                                    showPinIndicator: selectedTab < 2,
                                    currentPinboard: selectedTab >= 2 ? pinboards[selectedTab - 2] : nil,
                                    onUnassign: { [tab = selectedTab] in Task { await loadClips(tab: tab) } }
                                )
                                .id(index)
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 10)
                }
                .onChange(of: scrollIndex) { newIndex in
                    withAnimation(.easeInOut(duration: 0.25)) {
                        proxy.scrollTo(newIndex, anchor: .leading)
                    }
                }
            }

            arrowButton(systemImage: "chevron.right", enabled: scrollIndex < displayedClips.count - 1) {
                scrollIndex = min(displayedClips.count - 1, scrollIndex + 3)
            }
        }
        .frame(height: 165)
    }

    func arrowButton(systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(enabled ? .white : .white.opacity(0.2))
                .frame(width: 44, height: 165)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    // MARK: - Data

    @discardableResult
    func loadPinboards() async -> [Pinboard] {
        let boards = (try? await supabase.fetchPinboards()) ?? []
        pinboards = boards
        return boards
    }

    func loadClips(tab: Int? = nil) async {
        let activeTab = tab ?? selectedTab
        isLoading = true
        do {
            if activeTab == 1 {
                clips = try await supabase.fetchClips(search: searchText, pinnedOnly: true)
            } else if activeTab >= 2 {
                let boardIndex = activeTab - 2
                guard boardIndex < pinboards.count else { clips = []; isLoading = false; return }
                clips = try await supabase.fetchClipsInPinboard(pinboardId: pinboards[boardIndex].id)
            } else {
                clips = try await supabase.fetchClips(search: searchText)
            }
        } catch {
            print("❌ Failed to load clips: \(error)")
        }
        isLoading = false
        applyFilter()
    }
}

struct VisualEffectBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
