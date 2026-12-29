//
//  FirebaseManager+Storage.swift
//  DarentsApp
//
//  Extension for Firebase Storage operations
//

import Foundation
import FirebaseStorage

extension FirebaseManager {
    
    /// Uploads an image to Firebase Storage and returns the download URL
    /// - Parameters:
    ///   - imageData: The JPEG image data to upload
    ///   - completion: Called with either the download URL or an error
    func uploadPostImage(imageData: Data, completion: @escaping (Result<String, Error>) -> Void) {
        guard let userId = currentUserId else {
            print("❌ Upload failed: User not authenticated")
            completion(.failure(NSError(domain: "FirebaseManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])))
            return
        }
        
        print("📤 Starting image upload for user: \(userId)")
        print("   - Image size: \(imageData.count) bytes")
        
        // Create a unique filename using timestamp and user ID
        let timestamp = Date().timeIntervalSince1970
        let filename = "\(userId)_\(Int(timestamp)).jpg"
        
        // Get storage reference - use the default storage bucket
        let storage = Storage.storage()
        let storageRef = storage.reference().child("post_images/\(filename)")
        
        print("   - Storage path: post_images/\(filename)")
        print("   - Storage bucket: \(storage.reference().bucket)")
        
        // Set metadata
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        
        // Upload the image
        print("   - Beginning upload...")
        storageRef.putData(imageData, metadata: metadata) { uploadMetadata, error in
            if let error = error {
                print("❌ Upload failed: \(error.localizedDescription)")
                print("   - Error domain: \((error as NSError).domain)")
                print("   - Error code: \((error as NSError).code)")
                completion(.failure(error))
                return
            }
            
            print("✅ Upload successful!")
            print("   - Metadata: \(String(describing: uploadMetadata))")
            
            // Get download URL
            print("   - Fetching download URL...")
            storageRef.downloadURL { url, error in
                if let error = error {
                    print("❌ Failed to get download URL: \(error.localizedDescription)")
                    completion(.failure(error))
                    return
                }
                
                if let downloadURL = url?.absoluteString {
                    print("✅ Download URL obtained: \(downloadURL)")
                    completion(.success(downloadURL))
                } else {
                    print("❌ Download URL is nil")
                    completion(.failure(NSError(domain: "FirebaseManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to get download URL"])))
                }
            }
        }
    }
    
    /// Uploads a pet profile image to Firebase Storage and returns the download URL
    /// - Parameters:
    ///   - imageData: The JPEG image data to upload
    ///   - petId: The ID of the pet
    ///   - completion: Called with either the download URL or an error
    func uploadPetImage(imageData: Data, petId: String, completion: @escaping (Result<String, Error>) -> Void) {
        guard currentUserId != nil else {
            print("❌ Upload failed: User not authenticated")
            completion(.failure(NSError(domain: "FirebaseManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])))
            return
        }
        
        print("📤 Starting pet image upload for pet: \(petId)")
        print("   - Image size: \(imageData.count) bytes")
        
        // Create a unique filename using pet ID
        let filename = "\(petId).jpg"
        
        // Get storage reference
        let storage = Storage.storage()
        let storageRef = storage.reference().child("pet_images/\(filename)")
        
        print("   - Storage path: pet_images/\(filename)")
        
        // Set metadata
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        
        // Upload the image
        print("   - Beginning upload...")
        storageRef.putData(imageData, metadata: metadata) { uploadMetadata, error in
            if let error = error {
                print("❌ Upload failed: \(error.localizedDescription)")
                completion(.failure(error))
                return
            }
            
            print("✅ Upload successful!")
            
            // Get download URL
            print("   - Fetching download URL...")
            storageRef.downloadURL { url, error in
                if let error = error {
                    print("❌ Failed to get download URL: \(error.localizedDescription)")
                    completion(.failure(error))
                    return
                }
                
                if let downloadURL = url?.absoluteString {
                    print("✅ Download URL obtained: \(downloadURL)")
                    completion(.success(downloadURL))
                } else {
                    print("❌ Download URL is nil")
                    completion(.failure(NSError(domain: "FirebaseManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to get download URL"])))
                }
            }
        }
    }
    
    /// Fetches social posts for a household (and public posts)
    /// - Parameters:
    ///   - householdId: The household ID to fetch posts for
    ///   - completion: Called with either the array of posts or an error
    func fetchSocialPosts(householdId: String, completion: @escaping (Result<[SocialPost], Error>) -> Void) {
        print("🔍 Fetching social posts for household: \(householdId)")
        
        // Fetch ALL posts (we'll filter in the app)
        // Note: In production, you'd want to add pagination and proper filtering
        db.collection("socialPosts")
            .order(by: "timestamp", descending: true)
            .limit(to: 100)  // Get most recent 100 posts
            .getDocuments { snapshot, error in
                if let error = error {
                    print("❌ Error fetching posts: \(error.localizedDescription)")
                    completion(.failure(error))
                    return
                }
                
                guard let documents = snapshot?.documents else {
                    print("⚠️ No documents returned")
                    completion(.success([]))
                    return
                }
                
                print("📊 Firestore returned \(documents.count) total posts")
                
                let allPosts = documents.compactMap { doc -> SocialPost? in
                    try? doc.data(as: SocialPost.self)
                }
                
                print("✅ Decoded \(allPosts.count) posts successfully")
                
                // Filter posts to show:
                // 1. Posts from user's household (householdId matches)
                // 2. Posts with audience "Everyone" (regardless of householdId)
                // 3. Posts with audience "Friends" (if implemented)
                let relevantPosts = allPosts.filter { post in
                    // Show household posts
                    if post.householdId == householdId {
                        return true
                    }
                    // Show "Everyone" posts
                    if post.audience == .everyone {
                        return true
                    }
                    // Show "Friends" posts (for now, show all friends posts)
                    if post.audience == .friends {
                        return true
                    }
                    return false
                }
                
                print("🎯 Filtered to \(relevantPosts.count) relevant posts:")
                for post in relevantPosts {
                    print("   - \(post.audience.rawValue): householdId=\(post.householdId ?? "nil"), caption=\(post.caption?.prefix(30) ?? "no caption")")
                }
                
                completion(.success(relevantPosts))
            }
    }
}
