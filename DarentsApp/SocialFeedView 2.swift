//
//  SocialFeedView.swift
//  DarentsApp
//
//  Modern, Professional Social Feed
//

import SwiftUI

struct SocialFeedView: View {
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var posts: [SocialPost] = []
    @State private var userProfiles: [String: HumanProfile] = [:]
    @State private var commentCounts: [String: Int] = [:]
    @State private var isLoading = false
    @State private var selectedAudience: PostAudience? = nil
    @State private var refreshTrigger = 0 // Used to force UI refresh
    
    var filteredPosts: [SocialPost] {
        if let audience = selectedAudience {
            return posts.filter { $0.audience == audience }
        }
        return posts
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                DarentsDesign.Colors.cream
                    .ignoresSafeArea()
                
                if isLoading {
                    ProgressView()
                        .controlSize(.large)
                } else if posts.isEmpty {
                    EmptyFeedView()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredPosts) { post in
                                SocialPostCard(
                                    post: post,
                                    authorProfile: userProfiles[post.userId],
                                    commentCount: commentCounts[post.id ?? ""] ?? 0,
                                    onLikeToggle: {
                                        // Reload posts after like/unlike to get fresh data
                                        Task {
                                            await reloadPostData()
                                        }
                                    },
                                    onCommentAdded: {
                                        // Increment comment count locally and reload
                                        if let postId = post.id {
                                            commentCounts[postId, default: 0] += 1
                                        }
                                        Task {
                                            await reloadPostData()
                                        }
                                    }
                                )
                                .id("\(post.id ?? "")-\(post.likeCount)-\(refreshTrigger)") // Force re-render when likes change
                            }
                        }
                        .padding(.vertical, 8)
                    }
                    .refreshable {
                        await loadPosts()
                    }
                }
            }
            .navigationTitle("Feed")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            selectedAudience = nil
                        } label: {
                            Label("All Posts", systemImage: "square.grid.2x2")
                        }
                        
                        Divider()
                        
                        ForEach(PostAudience.allCases) { audience in
                            Button {
                                selectedAudience = audience
                            } label: {
                                Label(audience.title, systemImage: audience.systemImage)
                            }
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .imageScale(.large)
                    }
                }
            }
            .onAppear {
                Task {
                    await loadPosts()
                }
            }
        }
    }
    
    @MainActor
    private func loadPosts() async {
        isLoading = true
        defer { isLoading = false }
        
        guard let userId = firebaseManager.currentUserId else { return }
        
        await withCheckedContinuation { continuation in
            firebaseManager.fetchUserData(userId: userId) { profile, _, _ in
                guard let householdId = profile?.primaryHouseholdId else {
                    print("⚠️ No primary household found")
                    continuation.resume()
                    return
                }
                
                // Fetch posts for the household
                self.firebaseManager.fetchSocialPosts(householdId: householdId) { result in
                    switch result {
                    case .success(let fetchedPosts):
                        print("✅ Loaded \(fetchedPosts.count) posts")
                        self.posts = fetchedPosts.sorted { $0.timestamp > $1.timestamp }
                        
                        // Load profiles and comments for the household
                        Task {
                            await self.loadHouseholdData(householdId: householdId, posts: fetchedPosts)
                        }
                        
                    case .failure(let error):
                        print("❌ Error loading posts: \(error.localizedDescription)")
                    }
                    continuation.resume()
                }
            }
        }
    }
    
    @MainActor
    private func reloadPostData() async {
        // Reload posts without showing loading indicator
        guard let userId = firebaseManager.currentUserId else { 
            print("❌ reloadPostData: No user ID")
            return 
        }
        
        print("🔄 Reloading post data...")
        
        await withCheckedContinuation { continuation in
            firebaseManager.fetchUserData(userId: userId) { profile, _, _ in
                guard let householdId = profile?.primaryHouseholdId else {
                    print("❌ reloadPostData: No household ID")
                    continuation.resume()
                    return
                }
                
                self.firebaseManager.fetchSocialPosts(householdId: householdId) { result in
                    if case .success(let fetchedPosts) = result {
                        print("✅ Reloaded \(fetchedPosts.count) posts from server")
                        
                        // Debug: Show like counts for each post
                        for post in fetchedPosts {
                            if let postId = post.id {
                                print("   Post \(postId): \(post.likeCount) likes, liked by: \(post.likes?.joined(separator: ", ") ?? "none")")
                            }
                        }
                        
                        DispatchQueue.main.async {
                            // Force update by creating new array
                            self.posts = fetchedPosts.sorted { $0.timestamp > $1.timestamp }
                            self.refreshTrigger += 1
                        }
                        
                        // Reload comment counts
                        for post in fetchedPosts {
                            guard let postId = post.id else { continue }
                            self.firebaseManager.fetchComments(postId: postId) { result in
                                if case .success(let comments) = result {
                                    DispatchQueue.main.async {
                                        self.commentCounts[postId] = comments.count
                                    }
                                }
                            }
                        }
                    } else {
                        print("❌ Failed to reload posts")
                    }
                    continuation.resume()
                }
            }
        }
    }
    
    @MainActor
    private func loadHouseholdData(householdId: String, posts: [SocialPost]) async {
        // Load all household members at once
        await withCheckedContinuation { continuation in
            firebaseManager.fetchHouseholdMembers(householdId: householdId) { result in
                if case .success(let members) = result {
                    DispatchQueue.main.async {
                        // Create a dictionary of userId -> HumanProfile
                        for member in members {
                            if let userId = member.userId {
                                self.userProfiles[userId] = member
                            }
                        }
                        print("✅ Loaded \(members.count) member profiles")
                    }
                }
                continuation.resume()
            }
        }
        
        // Load comment counts
        for post in posts {
            guard let postId = post.id else { continue }
            firebaseManager.fetchComments(postId: postId) { result in
                if case .success(let comments) = result {
                    DispatchQueue.main.async {
                        self.commentCounts[postId] = comments.count
                    }
                }
            }
        }
    }
}

// MARK: - Social Post Card

struct SocialPostCard: View {
    let post: SocialPost
    let authorProfile: HumanProfile?
    let commentCount: Int
    let onLikeToggle: (() -> Void)?
    let onCommentAdded: (() -> Void)?
    
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var loadedImage: UIImage?
    @State private var showingComments = false
    @State private var showingShareSheet = false
    @State private var isPreparingShare = false
    @State private var localLikeCount: Int
    @State private var localIsLiked: Bool
    
    init(post: SocialPost, authorProfile: HumanProfile?, commentCount: Int, onLikeToggle: (() -> Void)? = nil, onCommentAdded: (() -> Void)? = nil) {
        self.post = post
        self.authorProfile = authorProfile
        self.commentCount = commentCount
        self.onLikeToggle = onLikeToggle
        self.onCommentAdded = onCommentAdded
        
        // Initialize local state with current values
        _localLikeCount = State(initialValue: post.likeCount)
        _localIsLiked = State(initialValue: {
            guard let userId = FirebaseManager.shared.currentUserId,
                  let likes = post.likes else { return false }
            return likes.contains(userId)
        }())
    }
    
    var authorName: String {
        authorProfile?.name ?? "Loading..."
    }
    
    var authorInitials: String {
        let name = authorProfile?.name ?? "?"
        let components = name.components(separatedBy: " ")
        if components.count >= 2 {
            return String(components[0].prefix(1)) + String(components[1].prefix(1))
        }
        return String(name.prefix(1))
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 12) {
                // Avatar
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [DarentsDesign.Colors.brand, DarentsDesign.Colors.sage],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44, height: 44)
                    .overlay(
                        Text(authorInitials)
                            .font(.quicksand(16, .semibold))
                            .foregroundColor(.white)
                    )
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(authorName)
                        .font(.quicksand(15, .semibold))
                        .foregroundColor(.primary)
                    
                    HStack(spacing: 4) {
                        Text(post.timestamp.timeAgoDisplay())
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                        
                        Text("•")
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                        
                        Image(systemName: post.audience.systemImage)
                            .font(.qCaption2)
                        
                        Text(post.audience.title)
                            .font(.qCaption)
                    }
                    .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            .padding(16)
            
            // Image
            if let imageURL = post.imageURL {
                PostImageView(imageURL: imageURL, loadedImage: $loadedImage)
            }
            
            // Caption
            if let caption = post.caption, !caption.isEmpty {
                Text(caption)
                    .font(.quicksand(15))
                    .foregroundColor(.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            // Engagement Stats
            HStack(spacing: 12) {
                if localLikeCount > 0 {
                    Label("\(localLikeCount)", systemImage: "heart.fill")
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                }
                
                if commentCount > 0 {
                    Label("\(commentCount)", systemImage: "bubble.left.fill")
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            
            Divider()
                .padding(.horizontal, 16)
            
            // Actions
            HStack(spacing: 0) {
                // Like
                Button(action: toggleLike) {
                    Label(localIsLiked ? "Liked" : "Like", systemImage: localIsLiked ? "heart.fill" : "heart")
                        .font(.quicksand(14, .medium))
                        .foregroundColor(localIsLiked ? .red : .primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                
                // Comment
                Button(action: { showingComments = true }) {
                    Label("Comment", systemImage: "bubble.left")
                        .font(.quicksand(14, .medium))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                
                // Share
                Button(action: prepareShare) {
                    if isPreparingShare {
                        HStack {
                            ProgressView()
                                .controlSize(.small)
                            Text("Share")
                        }
                        .font(.quicksand(14, .medium))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    } else {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.quicksand(14, .medium))
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                }
                .disabled(isPreparingShare)
            }
            .padding(.horizontal, 8)
        }
        .background(DarentsDesign.Colors.card)
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.05), radius: 5, x: 0, y: 2)
        .padding(.horizontal)
        .sheet(isPresented: $showingComments) {
            CommentsView(post: post, authorProfile: authorProfile, onCommentAdded: {
                onCommentAdded?()
            })
        }
        .sheet(isPresented: $showingShareSheet) {
            ShareSheet(items: shareItems())
        }
        .onChange(of: post.likeCount) { newValue in
            localLikeCount = newValue
        }
        .onChange(of: post.likes) { _ in
            if let userId = firebaseManager.currentUserId, let likes = post.likes {
                localIsLiked = likes.contains(userId)
            }
        }
    }
    
    private func shareItems() -> [Any] {
        var items: [Any] = []
        
        // Always include the image if available
        if let image = loadedImage {
            items.append(image)
        }
        
        // Add caption as text
        if let caption = post.caption, !caption.isEmpty {
            items.append(caption)
        }
        
        // If we somehow don't have the image but have a URL, add the URL as fallback
        if loadedImage == nil, let imageURL = post.imageURL, let url = URL(string: imageURL) {
            items.append(url)
        }
        
        return items
    }
    
    private func prepareShare() {
        // If there's an image URL, always ensure it's loaded before sharing
        if let imageURL = post.imageURL {
            // If already loaded, share immediately
            if loadedImage != nil {
                showingShareSheet = true
                return
            }
            
            // Otherwise, load it first
            guard let url = URL(string: imageURL) else {
                print("❌ Invalid image URL for sharing")
                showingShareSheet = true
                return
            }
            
            print("📥 Loading image for sharing...")
            isPreparingShare = true
            
            URLSession.shared.dataTask(with: url) { data, response, error in
                DispatchQueue.main.async {
                    self.isPreparingShare = false
                    
                    if let error = error {
                        print("❌ Error loading image for share: \(error.localizedDescription)")
                    } else if let data = data, let image = UIImage(data: data) {
                        print("✅ Image loaded for sharing: \(image.size)")
                        self.loadedImage = image
                    } else {
                        print("⚠️ Could not create image from data")
                    }
                    
                    // Show share sheet regardless (will share caption even if image fails)
                    self.showingShareSheet = true
                }
            }.resume()
        } else {
            // No image, just share caption
            showingShareSheet = true
        }
    }
    
    private func toggleLike() {
        guard let postId = post.id else { 
            print("❌ No post ID available")
            return 
        }
        
        print("🔄 Toggle like tapped for post: \(postId)")
        print("   Current user ID: \(firebaseManager.currentUserId ?? "nil")")
        print("   Currently liked: \(localIsLiked)")
        print("   Current like count: \(localLikeCount)")
        
        let wasLiked = localIsLiked
        
        // Optimistic update - update UI immediately
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            localIsLiked.toggle()
            if localIsLiked {
                localLikeCount += 1
            } else {
                localLikeCount = max(0, localLikeCount - 1)
            }
        }
        
        print("   Optimistic update: nowLiked=\(localIsLiked), newCount=\(localLikeCount)")
        
        // Sync with Firebase
        let action = localIsLiked ? firebaseManager.likePost : firebaseManager.unlikePost
        action(postId) { error in
            if let error = error {
                print("❌ Firebase error: \(error.localizedDescription)")
                // Revert on error
                DispatchQueue.main.async {
                    withAnimation {
                        self.localIsLiked = wasLiked
                        if wasLiked {
                            self.localLikeCount += 1
                        } else {
                            self.localLikeCount = max(0, self.localLikeCount - 1)
                        }
                    }
                }
            } else {
                print("✅ Firebase update successful!")
                // Wait a bit then reload from server
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    print("🔄 Triggering reload from server...")
                    self.onLikeToggle?()
                }
            }
        }
    }
}

// MARK: - Post Image View

struct PostImageView: View {
    let imageURL: String
    @Binding var loadedImage: UIImage?
    @State private var isLoading = true
    @State private var loadError = false
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if isLoading {
                    Rectangle()
                        .fill(DarentsDesign.Colors.cream)
                        .overlay(
                            ProgressView()
                                .controlSize(.regular)
                        )
                } else if let image = loadedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.width)
                        .clipped()
                } else if loadError {
                    Rectangle()
                        .fill(DarentsDesign.Colors.cream)
                        .overlay(
                            VStack(spacing: 8) {
                                Image(systemName: "photo")
                                    .font(.qTitle)
                                    .foregroundColor(.secondary)
                                Text("Unable to load")
                                    .font(.qCaption)
                                    .foregroundColor(.secondary)
                            }
                        )
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.width)
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear {
            loadImage()
        }
    }
    
    private func loadImage() {
        guard let url = URL(string: imageURL) else {
            loadError = true
            isLoading = false
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, _, error in
            DispatchQueue.main.async {
                isLoading = false
                
                if let data = data, let image = UIImage(data: data) {
                    loadedImage = image
                } else {
                    loadError = true
                }
            }
        }.resume()
    }
}

// MARK: - Comments View

struct CommentsView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    let post: SocialPost
    let authorProfile: HumanProfile?
    let onCommentAdded: (() -> Void)?
    
    @State private var comments: [Comment] = []
    @State private var commentAuthors: [String: HumanProfile] = [:]
    @State private var newCommentText = ""
    @State private var isLoading = false
    @State private var isPosting = false
    @State private var commentToDelete: Comment?
    @State private var showingDeleteConfirmation = false
    @FocusState private var isCommentFieldFocused: Bool
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if isLoading {
                    Spacer()
                    ProgressView()
                    Spacer()
                } else if comments.isEmpty {
                    Spacer()
                    VStack(spacing: 16) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.quicksand(50))
                            .foregroundColor(.secondary)
                        
                        Text("No comments yet")
                            .font(.qHeadline)
                            .foregroundColor(.secondary)
                        
                        Text("Be the first to comment!")
                            .font(.qSubheadline)
                            .foregroundColor(.secondary)
                        
                        // Debug info
                        Text("Debug: \(comments.count) comments loaded")
                            .font(.qCaption2)
                            .foregroundColor(DarentsDesign.Colors.destructive)
                    }
                    Spacer()
                } else {
                    // Comments list header
                    HStack {
                        Text("\(comments.count) \(comments.count == 1 ? "Comment" : "Comments")")
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                            .padding(.horizontal)
                            .padding(.top, 8)
                        Spacer()
                    }
                    
                    List {
                        ForEach(comments) { comment in
                            VStack(spacing: 0) {
                                CommentRow(
                                    comment: comment,
                                    author: commentAuthors[comment.userId],
                                    onDelete: nil // Remove the tap-to-delete, use swipe instead
                                )
                                
                                Divider()
                                    .padding(.leading, 60)
                            }
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .listRowBackground(DarentsDesign.Colors.cream)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                // Only show delete for current user's comments
                                if comment.userId == firebaseManager.currentUserId {
                                    Button(role: .destructive) {
                                        commentToDelete = comment
                                        showingDeleteConfirmation = true
                                    } label: {
                                        Label("Delete", systemImage: "trash.fill")
                                    }
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                    .background(DarentsDesign.Colors.cream)
                }
                
                Divider()
                
                // Comment Input
                HStack(spacing: 12) {
                    TextField("Write a comment...", text: $newCommentText, axis: .vertical)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(DarentsDesign.Colors.cream)
                        .cornerRadius(20)
                        .focused($isCommentFieldFocused)
                        .lineLimit(1...4)
                    
                    Button(action: postComment) {
                        if isPosting {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.quicksand(32))
                                .foregroundColor(newCommentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .secondary : .blue)
                        }
                    }
                    .disabled(newCommentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isPosting)
                }
                .padding()
                .background(DarentsDesign.Colors.card)
            }
            .background(DarentsDesign.Colors.cream.ignoresSafeArea())
            .navigationTitle("Comments")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                print("📱 CommentsView appeared for post: \(post.id ?? "no-id")")
                print("   Current comments count: \(comments.count)")
                loadComments()
            }
            .confirmationDialog(
                "Delete Comment",
                isPresented: $showingDeleteConfirmation,
                presenting: commentToDelete
            ) { comment in
                Button("Delete", role: .destructive) {
                    deleteComment(comment)
                }
                Button("Cancel", role: .cancel) {
                    commentToDelete = nil
                }
            } message: { comment in
                Text("Are you sure you want to delete this comment? This action cannot be undone.")
            }
        }
    }
    
    private func deleteComment(_ comment: Comment) {
        guard let commentId = comment.id else {
            print("❌ No comment ID to delete")
            return
        }
        
        print("🗑️ Deleting comment: \(commentId)")
        
        firebaseManager.deleteComment(commentId: commentId) { error in
            DispatchQueue.main.async {
                if let error = error {
                    print("❌ Error deleting comment: \(error.localizedDescription)")
                    // TODO: Show error alert to user
                } else {
                    print("✅ Comment deleted successfully!")
                    
                    // Remove from local array with animation
                    withAnimation {
                        self.comments.removeAll { $0.id == commentId }
                    }
                    
                    // Reload comments to ensure sync
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        self.loadComments()
                        self.onCommentAdded?() // Notify parent to update count
                    }
                }
                
                self.commentToDelete = nil
            }
        }
    }
    
    private func loadComments() {
        guard let postId = post.id else { 
            print("❌ loadComments: No post ID")
            return 
        }
        
        print("🔄 Loading comments for post: \(postId)")
        isLoading = true
        
        firebaseManager.fetchComments(postId: postId) { result in
            DispatchQueue.main.async {
                isLoading = false
                
                switch result {
                case .success(let fetchedComments):
                    print("✅ Fetched \(fetchedComments.count) comments from Firebase")
                    
                    // Debug each comment
                    for (index, comment) in fetchedComments.enumerated() {
                        print("   Comment \(index + 1):")
                        print("      - ID: \(comment.id ?? "nil")")
                        print("      - User ID: \(comment.userId)")
                        print("      - Text: '\(comment.text)'")
                        print("      - Post ID: \(comment.postId)")
                        print("      - Timestamp: \(comment.timestamp)")
                    }
                    
                    self.comments = fetchedComments.sorted { $0.timestamp < $1.timestamp }
                    print("✅ Set \(self.comments.count) comments in UI")
                    
                    loadCommentAuthors(for: fetchedComments)
                    
                case .failure(let error):
                    print("❌ Error loading comments: \(error.localizedDescription)")
                }
            }
        }
    }
    
    private func loadCommentAuthors(for comments: [Comment]) {
        // Get household ID from post
        guard let householdId = post.householdId else { 
            print("⚠️ No householdId on post, can't load comment authors")
            return 
        }
        
        print("🔄 Loading comment authors from household: \(householdId)")
        
        firebaseManager.fetchHouseholdMembers(householdId: householdId) { result in
            if case .success(let members) = result {
                print("✅ Loaded \(members.count) household members for comment authors")
                DispatchQueue.main.async {
                    for member in members {
                        if let userId = member.userId {
                            self.commentAuthors[userId] = member
                            print("   - \(member.name) (ID: \(userId))")
                        }
                    }
                    print("✅ Comment authors dictionary has \(self.commentAuthors.count) entries")
                }
            } else {
                print("❌ Failed to load household members for comment authors")
            }
        }
    }
    
    private func postComment() {
        guard !isPosting else { 
            print("⚠️ Already posting a comment")
            return 
        }
        guard let postId = post.id else { 
            print("❌ No post ID for comment")
            return 
        }
        guard let userId = firebaseManager.currentUserId else { 
            print("❌ No current user ID")
            return 
        }
        
        let trimmedText = newCommentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { 
            print("⚠️ Comment text is empty")
            return 
        }
        
        print("💬 Posting comment to post: \(postId)")
        print("   User ID: \(userId)")
        print("   Text: '\(trimmedText)'")
        
        isPosting = true
        
        let comment = Comment(
            postId: postId,
            userId: userId,
            text: trimmedText
        )
        
        firebaseManager.addComment(comment: comment) { error in
            DispatchQueue.main.async {
                self.isPosting = false
                
                if let error = error {
                    print("❌ Error posting comment: \(error.localizedDescription)")
                } else {
                    print("✅ Comment posted to Firebase successfully!")
                    self.newCommentText = ""
                    self.isCommentFieldFocused = false
                    
                    // Wait a bit for Firebase to fully commit
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        print("🔄 Reloading comments...")
                        self.loadComments()
                        
                        // Notify parent after slight delay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            print("📢 Notifying parent of new comment...")
                            self.onCommentAdded?()
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Comment Row

struct CommentRow: View {
    let comment: Comment
    let author: HumanProfile?
    let onDelete: (() -> Void)? // Keep for backward compatibility but not used
    
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    var authorName: String {
        author?.name ?? "User"
    }
    
    var authorInitial: String {
        String(authorName.prefix(1))
    }
    
    var isCurrentUserComment: Bool {
        guard let currentUserId = firebaseManager.currentUserId else { return false }
        return comment.userId == currentUserId
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [DarentsDesign.Colors.brand, DarentsDesign.Colors.sage],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 36, height: 36)
                .overlay(
                    Text(authorInitial)
                        .font(.quicksand(14, .semibold))
                        .foregroundColor(.white)
                )
            
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(authorName)
                        .font(.qSubheadline)
                        .fontWeight(.semibold)
                    
                    if isCurrentUserComment {
                        Text("(You)")
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                    }
                    
                    Text("•")
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                    
                    Text(comment.timestamp.timeAgoDisplay())
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                }
                
                Text(comment.text)
                    .font(.qBody)
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Spacer()
        }
        .padding()
        .background(DarentsDesign.Colors.card)
    }
}

// MARK: - Empty Feed View

struct EmptyFeedView: View {
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.quicksand(64))
                .foregroundStyle(
                    LinearGradient(
                        colors: [DarentsDesign.Colors.brand, DarentsDesign.Colors.sage],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            
            VStack(spacing: 8) {
                Text("No Posts Yet")
                    .font(.qTitle2)
                    .fontWeight(.bold)
                
                Text("Share your pet moments with your household")
                    .font(.qSubheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
            
            Text("Tap the Post tab to create your first post")
                .font(.qCaption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Share Sheet

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        return controller
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Helper Extension

extension Double {
    func timeAgoDisplay() -> String {
        let date = Date(timeIntervalSince1970: self)
        let now = Date()
        let components = Calendar.current.dateComponents([.second, .minute, .hour, .day, .weekOfYear], from: date, to: now)
        
        if let week = components.weekOfYear, week > 0 {
            return week == 1 ? "1w" : "\(week)w"
        }
        if let day = components.day, day > 0 {
            return day == 1 ? "1d" : "\(day)d"
        }
        if let hour = components.hour, hour > 0 {
            return hour == 1 ? "1h" : "\(hour)h"
        }
        if let minute = components.minute, minute > 0 {
            return minute == 1 ? "1m" : "\(minute)m"
        }
        if let second = components.second, second > 30 {
            return "\(second)s"
        }
        return "now"
    }
}

// MARK: - Preview

#Preview {
    SocialFeedView()
}
