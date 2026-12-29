//
//  SocialFeedFeatures.swift
//  Quick Reference for Social Feed Customization
//

import SwiftUI

/*
 
 CUSTOMIZING YOUR SOCIAL FEED
 ============================
 
 1. CHANGE IMAGE COMPRESSION QUALITY
 -----------------------------------
 In PostComposerView.swift, line ~166:
 
 image.jpegData(compressionQuality: 0.6)
 
 - 0.0 = lowest quality, smallest size
 - 1.0 = highest quality, largest size
 - 0.6 = recommended balance
 - 0.4 = good for slow connections
 - 0.8 = higher quality for important photos
 
 
 2. CHANGE POST LIMIT
 --------------------
 In FirebaseManager+Storage.swift, line ~65:
 
 .limit(to: 50)  // Number of posts to load
 
 
 3. CUSTOMIZE POST CARD APPEARANCE
 ---------------------------------
 In SocialFeedView.swift, SocialPostCard view:
 
 // Avatar size (line ~147)
 .frame(width: 40, height: 40)
 
 // Card padding (line ~162)
 .padding(.horizontal, 16)
 
 // Image aspect ratio (line ~268)
 .aspectRatio(1, contentMode: .fit)  // 1:1 square (Instagram-style)
 .aspectRatio(4/3, contentMode: .fit)  // 4:3 landscape
 .aspectRatio(9/16, contentMode: .fit)  // 9:16 portrait (TikTok-style)
 
 
 4. ADD IMAGE CACHING (RECOMMENDED FOR PRODUCTION)
 -------------------------------------------------
 Replace PostImageView with a cached version:
 
 // Option A: Use Kingfisher library
 import Kingfisher
 
 KFImage(URL(string: imageURL))
     .resizable()
     .scaledToFill()
     .frame(width: geometry.size.width, height: geometry.size.width)
 
 // Option B: DIY with NSCache
 See example implementation below
 
 
 5. ADD PAGINATION
 -----------------
 Implement "load more" when reaching bottom:
 
 ScrollView {
     LazyVStack(spacing: 0) {
         ForEach(filteredPosts) { post in
             SocialPostCard(post: post, authorProfile: userProfiles[post.userId])
         }
         
         // Load more trigger
         Color.clear
             .frame(height: 1)
             .onAppear {
                 loadMorePosts()
             }
     }
 }
 
 
 6. CUSTOMIZE TIME DISPLAY
 -------------------------
 In SocialFeedView.swift, timeAgoDisplay() extension:
 
 - "1m" = 1 minute ago
 - "1h" = 1 hour ago
 - "1d" = 1 day ago
 - "1w" = 1 week ago
 
 Change format in lines ~264-278
 
 
 7. ADD LIKE FUNCTIONALITY
 -------------------------
 
 // Update SocialPost model
 struct SocialPost {
     var likeCount: Int = 0
     var likedByUserIds: [String] = []
 }
 
 // In SocialPostCard
 @State private var isLiked = false
 @State private var likeCount = 0
 
 Button(action: toggleLike) {
     Image(systemName: isLiked ? "heart.fill" : "heart")
         .foregroundColor(isLiked ? .red : .primary)
 }
 Text("\(likeCount)")
 
 
 8. ADD COMMENTS
 ---------------
 
 // Create Comment model
 struct PostComment: Codable, Identifiable {
     var id: String?
     var postId: String
     var userId: String
     var text: String
     var timestamp: Double
 }
 
 // Add comment count to post card
 NavigationLink(destination: CommentsView(post: post)) {
     HStack {
         Image(systemName: "bubble.right")
         Text("\(commentCount)")
     }
 }
 
 
 9. PERFORMANCE OPTIMIZATIONS
 ----------------------------
 
 // A) Lazy loading images
 Use LazyVStack (already implemented) ✅
 
 // B) Image caching
 Implement NSCache or use Kingfisher
 
 // C) Prefetching
 Preload images for next posts while scrolling
 
 // D) Reduce image resolution
 Create thumbnails in Firebase Storage
 
 // E) Pagination
 Load posts in batches (20-50 at a time)
 
 
 10. FIREBASE STORAGE COSTS
 --------------------------
 
 Pricing (as of 2026):
 - Storage: $0.026/GB per month
 - Download: $0.12/GB
 - Upload: Free
 
 Example costs:
 - 1000 posts with 500KB images = 500MB storage = $0.013/month
 - 10,000 views per day = ~5GB downloads = $18/month
 
 Cost optimization:
 - Compress images (done ✅)
 - Use CDN or Firebase Hosting for images
 - Implement image caching in app
 - Use smaller thumbnails for feed, full-size for detail view
 
 */

// MARK: - Example: Simple Image Cache Implementation

class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSString, UIImage>()
    
    private init() {
        cache.countLimit = 100 // Max 100 images
        cache.totalCostLimit = 50 * 1024 * 1024 // Max 50MB
    }
    
    func get(url: String) -> UIImage? {
        return cache.object(forKey: url as NSString)
    }
    
    func set(url: String, image: UIImage) {
        cache.setObject(image, forKey: url as NSString)
    }
}

// MARK: - Example: Cached Image View

struct CachedPostImageView: View {
    let imageURL: String
    @State private var image: UIImage?
    @State private var isLoading = true
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if isLoading {
                    ProgressView()
                } else if let image = image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.width)
                        .clipped()
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear {
            loadImage()
        }
    }
    
    private func loadImage() {
        // Check cache first
        if let cachedImage = ImageCache.shared.get(url: imageURL) {
            self.image = cachedImage
            self.isLoading = false
            return
        }
        
        // Download if not cached
        guard let url = URL(string: imageURL) else { return }
        
        URLSession.shared.dataTask(with: url) { data, _, _ in
            if let data = data, let downloadedImage = UIImage(data: data) {
                // Cache it
                ImageCache.shared.set(url: imageURL, image: downloadedImage)
                
                DispatchQueue.main.async {
                    self.image = downloadedImage
                    self.isLoading = false
                }
            }
        }.resume()
    }
}

// MARK: - Example: Pagination Implementation

extension SocialFeedView {
    
    /*
    // Add to SocialFeedView state
    @State private var lastDocument: DocumentSnapshot?
    @State private var canLoadMore = true
    @State private var isLoadingMore = false
    
    // Add to bottom of LazyVStack
    if canLoadMore && !posts.isEmpty {
        HStack {
            if isLoadingMore {
                ProgressView()
                    .padding()
            }
        }
        .onAppear {
            loadMorePosts()
        }
    }
    
    private func loadMorePosts() {
        guard !isLoadingMore, canLoadMore else { return }
        isLoadingMore = true
        
        // Implement pagination with Firestore cursors
        // firebaseManager.fetchMorePosts(after: lastDocument) { ... }
        
        // After loading:
        isLoadingMore = false
        if newPosts.count < 20 {
            canLoadMore = false
        }
    }
    */
}

// MARK: - Example: Pull-to-Refresh Enhancement

extension SocialFeedView {
    /*
    // Already implemented with .refreshable ✅
    
    // To add loading indicator at top:
    ScrollView {
        if isRefreshing {
            ProgressView()
                .padding()
        }
        
        LazyVStack {
            // ... posts
        }
    }
    .refreshable {
        await loadPosts()
    }
    */
}
