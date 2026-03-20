import Supabase
import Combine
import Foundation

class SupabaseManager: ObservableObject {
    static let shared = SupabaseManager()

    let client: SupabaseClient
    @Published var currentUser: User?
    @Published var isAuthenticated = false

    private init() {
        client = SupabaseClient(
            supabaseURL: URL(string: Secrets.supabaseURL)!,
            supabaseKey: Secrets.supabaseKey
        )
        Task { await checkSession() }
    }

    func checkSession() async {
        let user = try? await client.auth.session.user
        await MainActor.run {
            currentUser = user
            isAuthenticated = user != nil
        }
    }

    func signIn(email: String, password: String) async throws {
        let session = try await client.auth.signIn(email: email, password: password)
        await MainActor.run {
            currentUser = session.user
            isAuthenticated = true
        }
    }

    func signUp(email: String, password: String) async throws {
        let response = try await client.auth.signUp(email: email, password: password)
        await MainActor.run {
            currentUser = response.user
            isAuthenticated = true
        }
    }

    func signOut() async throws {
        try await client.auth.signOut()
        await MainActor.run {
            currentUser = nil
            isAuthenticated = false
        }
    }

    func saveClip(content: String, type: String, sourceApp: String? = nil, sourceAppName: String? = nil) async throws {
        let userId: UUID
        if let uid = currentUser?.id {
            userId = uid
        } else if let user = try? await client.auth.session.user {
            userId = user.id
            await MainActor.run {
                currentUser = user
                isAuthenticated = true
            }
        } else {
            print("❌ saveClip: no authenticated user")
            return
        }

        struct InsertClip: Encodable {
            let content: String
            let type: String
            let user_id: UUID
            let pinned: Bool
            let source_app: String?
            let source_app_name: String?
        }

        try await client
            .from("clips")
            .insert(InsertClip(content: content, type: type, user_id: userId, pinned: false, source_app: sourceApp, source_app_name: sourceAppName))
            .execute()
    }

    func fetchClips(search: String = "", pinnedOnly: Bool = false) async throws -> [Clip] {
        var query = client
            .from("clips")
            .select()

        if pinnedOnly {
            query = query.eq("pinned", value: true)
        }
        if !search.isEmpty {
            query = query.ilike("content", pattern: "%\(search)%")
        }

        let response: [Clip] = try await query
            .order("pinned", ascending: false)
            .order("created_at", ascending: false)
            .limit(200)
            .execute()
            .value
        return response
    }

    func deleteClip(id: UUID) async throws {
        try await client
            .from("clips")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }

    // MARK: - Pinboards

    func fetchPinboards() async throws -> [Pinboard] {
        let response: [Pinboard] = try await client
            .from("pinboards")
            .select()
            .order("created_at", ascending: true)
            .execute()
            .value
        return response
    }

    func createPinboard(name: String, color: String? = nil) async throws -> Pinboard {
        guard let userId = currentUser?.id else { throw URLError(.userAuthenticationRequired) }
        struct Insert: Encodable { let name: String; let user_id: UUID }
        let response: Pinboard = try await client
            .from("pinboards")
            .insert(Insert(name: name, user_id: userId))
            .select()
            .single()
            .execute()
            .value
        return response
    }

    func renamePinboard(id: UUID, name: String) async throws {
        try await client
            .from("pinboards")
            .update(["name": name])
            .eq("id", value: id.uuidString)
            .execute()
    }

    func updatePinboardColor(id: UUID, color: String) async throws {
        try await client
            .from("pinboards")
            .update(["color": color])
            .eq("id", value: id.uuidString)
            .execute()
    }

    func deletePinboard(id: UUID) async throws {
        try await client
            .from("pinboards")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }

    func addClipToPinboard(clipId: UUID, pinboardId: UUID) async throws {
        struct Insert: Encodable { let clip_id: UUID; let pinboard_id: UUID }
        try await client
            .from("pinboard_clips")
            .upsert(Insert(clip_id: clipId, pinboard_id: pinboardId))
            .execute()
    }

    func removeClipFromPinboard(clipId: UUID, pinboardId: UUID) async throws {
        try await client
            .from("pinboard_clips")
            .delete()
            .eq("clip_id", value: clipId.uuidString)
            .eq("pinboard_id", value: pinboardId.uuidString)
            .execute()
    }

    func fetchClipsInPinboard(pinboardId: UUID) async throws -> [Clip] {
        struct PinboardClip: Decodable { let clip_id: UUID }
        let pinboardClips: [PinboardClip] = try await client
            .from("pinboard_clips")
            .select("clip_id")
            .eq("pinboard_id", value: pinboardId.uuidString)
            .execute()
            .value

        guard !pinboardClips.isEmpty else { return [] }

        let ids = pinboardClips.map { $0.clip_id.uuidString }
        let response: [Clip] = try await client
            .from("clips")
            .select()
            .in("id", values: ids)
            .order("created_at", ascending: false)
            .execute()
            .value
        return response
    }

    func togglePin(clip: Clip) async throws {
        try await client
            .from("clips")
            .update(["pinned": !clip.pinned])
            .eq("id", value: clip.id.uuidString)
            .execute()
    }
}
