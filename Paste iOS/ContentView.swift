//
//  ContentView.swift
//  Paste iOS
//
//  Created by Miroslav Kartalski on 18/03/2026.
//

import SwiftUI

struct ContentView: View {
    @ObservedObject var supabase = SupabaseManager.shared
    @State private var clips: [Clip] = []
    @State private var searchText = ""
    @State private var isLoading = false

    var body: some View {
        if !supabase.isAuthenticated {
            AuthView()
        } else {
            NavigationView {
                Group {
                    if isLoading && clips.isEmpty {
                        ProgressView()
                    } else if clips.isEmpty {
                        Text(searchText.isEmpty ? "No clips yet." : "No results.")
                            .foregroundColor(.secondary)
                    } else {
                        List {
                            ForEach(clips) { clip in
                                iOSClipRowView(clip: clip)
                                    .swipeActions(edge: .trailing) {
                                        Button(role: .destructive) {
                                            Task {
                                                try? await supabase.deleteClip(id: clip.id)
                                                await loadClips()
                                            }
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }

                                        Button {
                                            Task {
                                                try? await supabase.togglePin(clip: clip)
                                                await loadClips()
                                            }
                                        } label: {
                                            Label(clip.pinned ? "Unpin" : "Pin",
                                                  systemImage: clip.pinned ? "pin.slash" : "pin")
                                        }
                                        .tint(.yellow)
                                    }
                                    .swipeActions(edge: .leading) {
                                        Button {
                                            UIPasteboard.general.string = clip.content
                                        } label: {
                                            Label("Copy", systemImage: "doc.on.doc")
                                        }
                                        .tint(.blue)
                                    }
                            }
                        }
                        .listStyle(.plain)
                    }
                }
                .navigationTitle("Paste")
                .searchable(text: $searchText)
                .onChange(of: searchText) { _ in Task { await loadClips() } }
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            Task { try? await supabase.signOut() }
                        } label: {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                        }
                    }
                }
                .task { await loadClips() }
                .refreshable { await loadClips() }
            }
        }
    }

    func loadClips() async {
        isLoading = true
        clips = (try? await supabase.fetchClips(search: searchText)) ?? []
        isLoading = false
    }
}

struct iOSClipRowView: View {
    let clip: Clip

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: clip.type.icon)
                    .foregroundColor(iconColor)
                    .font(.caption)
                if clip.pinned {
                    Image(systemName: "pin.fill")
                        .foregroundColor(.yellow)
                        .font(.caption)
                }
                Spacer()
                Text(clip.createdAt, style: .relative)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            Text(clip.content)
                .lineLimit(3)
                .font(.system(size: 14, design: clip.type == .code ? .monospaced : .default))
        }
        .padding(.vertical, 4)
    }

    var iconColor: Color {
        switch clip.type {
        case .text: return .blue
        case .url: return .green
        case .code: return .orange
        }
    }
}
