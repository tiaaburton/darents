//
//  FirebaseManager.swift
//  DarentsApp
//
//  Created by Tia Burton on 9/12/25.
//

import Foundation
import Firebase
import FirebaseAuth
import FirebaseFirestore
import FirebaseFirestoreSwift
import GoogleSignIn
import AuthenticationServices
import CryptoKit

// This class is an ObservableObject, so SwiftUI views can subscribe to its changes.
class FirebaseManager: ObservableObject {
    
    static let shared = FirebaseManager()
    
    // @Published properties will notify any listening views when their values change.
    @Published var isAuthenticated: Bool = false
    @Published var currentUserId: String?
    @Published var errorMessage: String?
    
    let db = Firestore.firestore()
    
    /// Returns the current user's email if authenticated
    var currentUserEmail: String? {
        return Auth.auth().currentUser?.email
    }
    
    private var authStateHandle: AuthStateDidChangeListenerHandle?
    var currentAppleSignInNonce: String?
    
    init() {
        // When FirebaseManager is created, start listening for authentication changes.
        addAuthStateListener()
    }
    
    deinit {
        // When FirebaseManager is destroyed, remove the listener to prevent memory leaks.
        if let handle = authStateHandle {
            Auth.auth().removeStateDidChangeListener(handle)
        }
    }
    
    func saveData(data: [String: Any], toCollection collection: String) {
            
        // Example: Saving data to a collection named 'users'
        db.collection(collection).addDocument(data: data) { error in
            if let error = error {
                print("Error adding document: \(error.localizedDescription)")
            } else {
                print("Document successfully added!")
            }
        }
    }

    /// Listens for changes to the user's sign-in state.
    private func addAuthStateListener() {
        authStateHandle = Auth.auth().addStateDidChangeListener { [weak self] (auth, user) in
            // Use DispatchQueue.main.async to ensure UI updates happen on the main thread.
            DispatchQueue.main.async {
                if let user = user {
                    // If a user is logged in:
                    print("🔐 Auth state: User logged in - \(user.uid)")
                    self?.isAuthenticated = true
                    self?.currentUserId = user.uid
                    self?.errorMessage = nil // Clear any previous error messages
                } else {
                    // If no user is logged in:
                    print("🔐 Auth state: No user - redirecting to login")
                    self?.isAuthenticated = false
                    self?.currentUserId = nil
                    self?.errorMessage = nil
                }
            }
        }
    }
    
    /// Force check current auth state and update accordingly
    func forceAuthStateRefresh() {
        DispatchQueue.main.async {
            if let currentUser = Auth.auth().currentUser {
                print("🔐 Force refresh: User exists - \(currentUser.uid)")
                self.isAuthenticated = true
                self.currentUserId = currentUser.uid
            } else {
                print("🔐 Force refresh: No user - signing out")
                self.isAuthenticated = false
                self.currentUserId = nil
            }
        }
    }
    
    // MARK: - Email/Password Authentication
    
    /// Signs a user up with an email and password.
    func signUp(email: String, password: String) {
        Auth.auth().createUser(withEmail: email, password: password) { [weak self] authResult, error in
            DispatchQueue.main.async {
                if let error = error {
                    self?.errorMessage = error.localizedDescription
                } else {
                    // The authStateListener will handle the state change
                    self?.errorMessage = nil
                }
            }
        }
    }
    
    /// Signs a user in with an email and password.
    func signIn(email: String, password: String) {
        Auth.auth().signIn(withEmail: email, password: password) { [weak self] authResult, error in
            DispatchQueue.main.async {
                if let error = error {
                    self?.errorMessage = error.localizedDescription
                } else {
                    // The authStateListener will handle the state change
                    self?.errorMessage = nil
                }
            }
        }
    }
    
    /// Sends a password reset email to the specified email address.
    func sendPasswordReset(email: String, completion: @escaping (Result<Void, Error>) -> Void) {
        Auth.auth().sendPasswordReset(withEmail: email) { error in
            DispatchQueue.main.async {
                if let error = error {
                    completion(.failure(error))
                } else {
                    completion(.success(()))
                }
            }
        }
    }
    
    // MARK: - Google Authentication
    
    /// Signs in with Google using a presenting view controller.
    func signInWithGoogle(presenting viewController: UIViewController, completion: @escaping (Result<User, Error>) -> Void) {
        guard let clientID = FirebaseApp.app()?.options.clientID else {
            completion(.failure(GoogleSignInError.missingClientID))
            return
        }
        
        // Configure Google Sign-In with the client ID.
        let config = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.configuration = config
        
        // Start the Google Sign-In authentication flow.
        GIDSignIn.sharedInstance.signIn(withPresenting: viewController) { [weak self] signInResult, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let authentication = signInResult?.user,
                  let idToken = authentication.idToken else {
                completion(.failure(GoogleSignInError.authenticationFailed))
                return
            }
            
            // Create a Google credential from the ID token.
            let credential = GoogleAuthProvider.credential(withIDToken: idToken.tokenString,
                                                           accessToken: authentication.accessToken.tokenString)
            
            // Sign in to Firebase with the Google credential.
            Auth.auth().signIn(with: credential) { authResult, error in
                if let error = error {
                    completion(.failure(error))
                } else if let user = authResult?.user {
                    completion(.success(user))
                } else {
                    completion(.failure(GoogleSignInError.authenticationFailed))
                }
            }
        }
    }
    
    enum GoogleSignInError: Error, LocalizedError {
        case missingClientID
        case authenticationFailed
        
        var errorDescription: String? {
            switch self {
            case .missingClientID:
                return "Google Client ID is missing. Check your Firebase configuration."
            case .authenticationFailed:
                return "Google authentication failed. Please try again."
            }
        }
    }

    // MARK: - Apple Authentication
    
    /// Signs in with Apple using an authorization request.
    func signInWithApple(request: ASAuthorizationAppleIDRequest, delegate: AppleSignInDelegate, completion: @escaping (Result<User, Error>) -> Void) {
        request.requestedScopes = [.fullName, .email]
        
        // Generate a cryptographically-secure nonce for the request.
        let nonce = randomNonceString()
        request.nonce = sha256(nonce)
        self.currentAppleSignInNonce = nonce
        
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = delegate
        
        delegate.onSignInComplete = { result in
            switch result {
            case .success(let credential):
                Auth.auth().signIn(with: credential) { authResult, error in
                    if let error = error {
                        completion(.failure(error))
                    } else if let user = authResult?.user {
                        completion(.success(user))
                    } else {
                        completion(.failure(AppleSignInError.authenticationFailed))
                    }
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
        
        controller.performRequests()
    }
    
    enum AppleSignInError: Error, LocalizedError {
        case authenticationFailed
        
        var errorDescription: String? {
            switch self {
            case .authenticationFailed:
                return "Apple authentication failed. Please try again."
            }
        }
    }
    
    // MARK: - Helper Functions
    
    /// Generates a secure random string for use as a nonce in Apple Sign-In.
    func randomNonceString(length: Int = 32) -> String {
        precondition(length > 0)
        let charset: [Character] =
            Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYAZabcdefghijklmnopqrstuvwxyz-._")
        var result = ""
        var remainingLength = length
        
        while remainingLength > 0 {
            let randoms: [UInt8] = (0 ..< 16).map { _ in
                var random: UInt8 = 0
                let errorCode = SecRandomCopyBytes(kSecRandomDefault, 1, &random)
                if errorCode != errSecSuccess {
                    fatalError("Unable to generate nonce. SecRandomCopyBytes failed with OSStatus \(errorCode)")
                }
                return random
            }
            
            randoms.forEach { random in
                if remainingLength == 0 {
                    return
                }
                
                if random < charset.count {
                    result.append(charset[Int(random)])
                    remainingLength -= 1
                }
            }
        }
        
        return result
    }
    
    /// Creates a SHA256 hash of a string.
    func sha256(_ input: String) -> String {
        let inputData = Data(input.utf8)
        let hashedData = SHA256.hash(data: inputData)
        let hashString = hashedData.compactMap {
            String(format: "%02x", $0)
        }.joined()
        
        return hashString
    }
    
    // MARK: - Sign Out
    
    /// Signs the user out of Firebase Auth.
    func signOut() {
        do {
            try Auth.auth().signOut()
            errorMessage = nil
        } catch let signOutError as NSError {
            DispatchQueue.main.async {
                self.errorMessage = "Error signing out: \(signOutError.localizedDescription)"
            }
        }
    }
    
    // MARK: - Account Deletion
    
    /// Deletes ONLY the Firebase Auth account (emergency cleanup for zombie accounts)
    func deleteAuthAccountOnly(completion: @escaping (Error?) -> Void) {
        guard let user = Auth.auth().currentUser else {
            print("⚠️ No current user to delete")
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "No user authenticated."]))
            return
        }
        
        print("🗑️ FirebaseManager.deleteAuthAccountOnly called (emergency cleanup)")
        print("   - Deleting auth account for: \(user.uid)")
        
        user.delete { error in
            if let error = error {
                print("❌ Error deleting auth account: \(error.localizedDescription)")
                completion(error)
            } else {
                print("✅ Auth account deleted!")
                
                DispatchQueue.main.async {
                    self.isAuthenticated = false
                    self.currentUserId = nil
                    self.errorMessage = nil
                    print("✅ Auth state cleared - redirecting to login")
                }
                
                completion(nil)
            }
        }
    }
    
    /// Deletes the user's account and all associated data
    func deleteUserAccount(completion: @escaping (Error?) -> Void) {
        guard let user = Auth.auth().currentUser,
              let userId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        print("🗑️ FirebaseManager.deleteUserAccount called")
        print("   - User ID: '\(userId)'")
        
        // Use a dispatch group to coordinate deletion of all user data
        let group = DispatchGroup()
        var deletionError: Error?
        
        // 1. Fetch and leave/delete all households
        group.enter()
        fetchUserHouseholds { result in
            switch result {
            case .success(let households):
                print("👥 Found \(households.count) households to process")
                
                if households.isEmpty {
                    group.leave()
                    return
                }
                
                let householdGroup = DispatchGroup()
                for household in households {
                    guard let householdId = household.id else { continue }
                    
                    householdGroup.enter()
                    
                    // If user is creator and only member, delete household
                    // Otherwise just leave it
                    if household.createdBy == userId && household.memberIds.count == 1 {
                        print("🗑️ Deleting household \(household.name) (last member)")
                        self.deleteHouseholdCompletely(householdId: householdId) { error in
                            if let error = error {
                                print("⚠️ Error deleting household: \(error.localizedDescription)")
                                deletionError = error
                            }
                            householdGroup.leave()
                        }
                    } else {
                        print("👋 Leaving household \(household.name)")
                        self.leaveHousehold(householdId: householdId) { error in
                            if let error = error {
                                print("⚠️ Error leaving household: \(error.localizedDescription)")
                                deletionError = error
                            }
                            householdGroup.leave()
                        }
                    }
                }
                
                householdGroup.notify(queue: .main) {
                    group.leave()
                }
                
            case .failure(let error):
                print("⚠️ Error fetching households: \(error.localizedDescription)")
                deletionError = error
                group.leave()
            }
        }
        
        // 2. Delete all human profiles associated with this user
        group.enter()
        db.collection("humanProfiles")
            .whereField("userId", isEqualTo: userId)
            .getDocuments { snapshot, error in
                if let error = error {
                    print("⚠️ Error fetching human profiles: \(error.localizedDescription)")
                    deletionError = error
                    group.leave()
                    return
                }
                
                let profileCount = snapshot?.documents.count ?? 0
                print("👤 Found \(profileCount) human profiles to delete")
                
                if profileCount == 0 {
                    group.leave()
                    return
                }
                
                let profileGroup = DispatchGroup()
                snapshot?.documents.forEach { document in
                    profileGroup.enter()
                    document.reference.delete { error in
                        if let error = error {
                            print("⚠️ Error deleting human profile: \(error.localizedDescription)")
                            deletionError = error
                        }
                        profileGroup.leave()
                    }
                }
                
                profileGroup.notify(queue: .main) {
                    group.leave()
                }
            }
        
        // 3. Delete user's legacy pets collection (old structure)
        group.enter()
        db.collection("users").document(userId).collection("pets").getDocuments { snapshot, error in
            if let error = error {
                print("⚠️ Error fetching legacy pets: \(error.localizedDescription)")
                deletionError = error
                group.leave()
                return
            }
            
            let petCount = snapshot?.documents.count ?? 0
            if petCount > 0 {
                print("🐾 Found \(petCount) legacy pets to delete")
                
                let petGroup = DispatchGroup()
                snapshot?.documents.forEach { document in
                    petGroup.enter()
                    document.reference.delete { error in
                        if let error = error {
                            print("⚠️ Error deleting legacy pet: \(error.localizedDescription)")
                            deletionError = error
                        }
                        petGroup.leave()
                    }
                }
                
                petGroup.notify(queue: .main) {
                    group.leave()
                }
            } else {
                group.leave()
            }
        }
        
        // 4. Delete user's legacy activities collection (old structure)
        group.enter()
        db.collection("users").document(userId).collection("activities").getDocuments { snapshot, error in
            if let error = error {
                print("⚠️ Error fetching legacy activities: \(error.localizedDescription)")
                deletionError = error
                group.leave()
                return
            }
            
            let activityCount = snapshot?.documents.count ?? 0
            if activityCount > 0 {
                print("📋 Found \(activityCount) legacy activities to delete")
                
                let activityGroup = DispatchGroup()
                snapshot?.documents.forEach { document in
                    activityGroup.enter()
                    document.reference.delete { error in
                        if let error = error {
                            print("⚠️ Error deleting legacy activity: \(error.localizedDescription)")
                            deletionError = error
                        }
                        activityGroup.leave()
                    }
                }
                
                activityGroup.notify(queue: .main) {
                    group.leave()
                }
            } else {
                group.leave()
            }
        }
        
        // 5. Delete any social posts by this user
        group.enter()
        db.collection("socialPosts")
            .whereField("userId", isEqualTo: userId)
            .getDocuments { snapshot, error in
                if let error = error {
                    print("⚠️ Error fetching social posts: \(error.localizedDescription)")
                    deletionError = error
                    group.leave()
                    return
                }
                
                let postCount = snapshot?.documents.count ?? 0
                if postCount > 0 {
                    print("📱 Found \(postCount) social posts to delete")
                    
                    let postGroup = DispatchGroup()
                    snapshot?.documents.forEach { document in
                        postGroup.enter()
                        document.reference.delete { error in
                            if let error = error {
                                print("⚠️ Error deleting social post: \(error.localizedDescription)")
                                deletionError = error
                            }
                            postGroup.leave()
                        }
                    }
                    
                    postGroup.notify(queue: .main) {
                        group.leave()
                    }
                } else {
                    group.leave()
                }
            }
        
        // 6. After all data is deleted, delete the user document and auth account
        group.notify(queue: .main) {
            // Log any errors that occurred, but don't stop the deletion
            if let error = deletionError {
                print("⚠️ Warning during account deletion process: \(error.localizedDescription)")
                print("   Continuing with Auth account deletion anyway...")
            }
            
            // Delete user document (best effort - might already be deleted)
            print("🗑️ Deleting user document")
            self.db.collection("users").document(userId).delete { error in
                if let error = error {
                    print("⚠️ Warning deleting user document: \(error.localizedDescription)")
                    print("   Continuing with Auth account deletion anyway...")
                }
                
                // ALWAYS try to delete the Firebase Auth account, regardless of previous errors
                print("🗑️ Deleting Firebase Auth account (critical step)")
                user.delete { error in
                    if let error = error {
                        print("❌ Error deleting auth account: \(error.localizedDescription)")
                        
                        // Even if auth deletion fails, try to clear state
                        DispatchQueue.main.async {
                            self.isAuthenticated = false
                            self.currentUserId = nil
                            print("⚠️ Auth deletion failed but state cleared")
                        }
                        
                        // Return the auth deletion error (most critical)
                        completion(error)
                    } else {
                        print("✅ User account deleted completely!")
                        
                        // Ensure the auth state is cleared immediately
                        DispatchQueue.main.async {
                            self.isAuthenticated = false
                            self.currentUserId = nil
                            self.errorMessage = nil
                            print("✅ Auth state cleared - user will be redirected to login")
                        }
                        
                        // Return success even if there were non-critical errors earlier
                        completion(deletionError)
                    }
                }
            }
        }
    }
    
    // MARK: - Firestore Operations
    
    /// Saves a user profile and their pets to Firestore using a batch write.
    func saveUserData(userProfile: UserProfile, petProfiles: [PetProfile], completion: @escaping (Error?) -> Void) {
        guard let userId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        let userDocumentRef = db.collection("users").document(userId)
        let batch = db.batch()
        
        do {
            // Write the user profile to the batch
            try batch.setData(from: userProfile, forDocument: userDocumentRef)
            
            // Write each pet profile to a sub-collection in the batch
            for pet in petProfiles {
                // Use the document ID from Firestore if available, otherwise generate a new one
                let petId = pet.id ?? UUID().uuidString
                let petDocumentRef = userDocumentRef.collection("pets").document(petId)
                try batch.setData(from: pet, forDocument: petDocumentRef)
            }
            
            // Commit all writes at once
            batch.commit(completion: completion)
            
        } catch {
            completion(error)
        }
    }
    
    /// Fetches the user and pet profiles from Firestore.
    func fetchUserData(userId: String, completion: @escaping (UserProfile?, [PetProfile]?, Error?) -> Void) {
        let userDocumentRef = db.collection("users").document(userId)
        
        // 1. Fetch User Profile
        userDocumentRef.getDocument(as: UserProfile.self) { result in
            switch result {
            case .success(let userProfile):
                // 2. If user profile is found, fetch their pets
                let petsCollectionRef = userDocumentRef.collection("pets")
                petsCollectionRef.getDocuments { (querySnapshot, error) in
                    if let error = error {
                        completion(nil, nil, error)
                        return
                    }
                    
                    let petProfiles = querySnapshot?.documents.compactMap({ document -> PetProfile? in
                        try? document.data(as: PetProfile.self)
                    }) ?? []
                    
                    completion(userProfile, petProfiles, nil)
                }
                
            case .failure(let error):
                // Handle case where user profile might not exist or other error
                completion(nil, nil, error)
            }
        }
    }
    
    // Function to create an activity in Firestore (Legacy - for old user-based structure)
    func createActivity(activity: ActivityLog) {
        guard let userId = currentUserId else {
            print("Error: User ID is not available.")
            return
        }

        let activityData: [String: Any] = [
            "type": activity.type.rawValue,
            "timestamp": Timestamp(date: activity.timestamp),
            "notes": activity.notes,
            "petId": activity.petId  // Now a string, no need to convert
        ]

        db.collection("users").document(userId).collection("activities").addDocument(data: activityData) { error in
            if let error = error {
                print("Error adding activity: \(error.localizedDescription)")
            } else {
                print("Activity added successfully.")
            }
        }
    }

    // Function to fetch activities from Firestore (Legacy - for old user-based structure)
    func fetchActivities(for petId: String, completion: @escaping ([ActivityLog]) -> Void) {
        guard let userId = currentUserId else {
            completion([])
            return
        }

        db.collection("users").document(userId).collection("activities")
            .whereField("petId", isEqualTo: petId) // Now comparing strings directly
            .order(by: "timestamp", descending: true)
            .getDocuments { (querySnapshot, error) in
                if let error = error {
                    print("Error fetching activities: \(error.localizedDescription)")
                    completion([])
                    return
                }

                var activities: [ActivityLog] = []
                for document in querySnapshot!.documents {
                    let data = document.data()
                    if let typeString = data["type"] as? String,
                       let timestamp = data["timestamp"] as? Timestamp,
                       let notes = data["notes"] as? String,
                       let petId = data["petId"] as? String {  // Directly use string
                        let activity = ActivityLog(type: ActivityType(rawValue: typeString) ?? .walk,
                                                   timestamp: timestamp.dateValue(),
                                                   notes: notes,
                                                   petId: petId)
                        activities.append(activity)
                    }
                }
                completion(activities)
            }
    }

    // Function to create a feed post in Firestore
    func createFeedPost(post: FeedPost) {
        guard currentUserId != nil else {
            print("Error: User ID is not available.")
            return
        }

        var postData: [String: Any] = [
            "petName": post.petName,
            "activityType": post.activityType.rawValue,
            "timestamp": post.timestamp, // Store the Double timestamp
            "notes": post.notes
        ]
        
        // Include householdId if available
        if let householdId = post.householdId {
            postData["householdId"] = householdId
        }

        db.collection("feed").addDocument(data: postData) { error in
            if let error = error {
                print("Error adding feed post: \(error.localizedDescription)")
            } else {
                print("Feed post added successfully.")
            }
        }
    }
    
    // Function to create a social post in Firestore
    func createSocialPost(post: SocialPost, completion: @escaping (Error?) -> Void) {
        guard currentUserId != nil else {
            print("Error: User ID is not available.")
            completion(NSError(domain: "FirebaseManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"]))
            return
        }

        var postData: [String: Any] = [
            "userId": post.userId,
            "audience": post.audience.rawValue,
            "timestamp": post.timestamp
        ]
        
        if let householdId = post.householdId {
            postData["householdId"] = householdId
        }
        
        if let caption = post.caption {
            postData["caption"] = caption
        }
        
        if let imageURL = post.imageURL {
            postData["imageURL"] = imageURL
        }

        db.collection("socialPosts").addDocument(data: postData) { error in
            if let error = error {
                print("Error adding social post: \(error.localizedDescription)")
                completion(error)
            } else {
                print("Social post added successfully.")
                completion(nil)
            }
        }
    }
    

    
    // Function to delete a document from a collection
    func deleteData(withId documentId: String, fromCollection collection: String, completion: ((Error?) -> Void)? = nil) {
        db.collection(collection).document(documentId).delete { error in
            if let error = error {
                print("Error deleting document: \(error.localizedDescription)")
                completion?(error)
            } else {
                print("Document successfully deleted!")
                completion?(nil)
            }
        }
    }
    
    // MARK: - Update Pet Profile
    
    /// Updates an existing pet profile in Firestore
    func updatePetProfile(pet: PetProfile, completion: @escaping (Error?) -> Void) {
        guard let userId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        guard let petId = pet.id else {
            completion(NSError(domain: "com.darents.app", code: 400, userInfo: [NSLocalizedDescriptionKey: "Pet ID is missing."]))
            return
        }
        
        let petDocumentRef = db.collection("users").document(userId).collection("pets").document(petId)
        
        do {
            try petDocumentRef.setData(from: pet, merge: true) { error in
                if let error = error {
                    print("Error updating pet profile: \(error.localizedDescription)")
                    completion(error)
                } else {
                    print("Pet profile updated successfully.")
                    completion(nil)
                }
            }
        } catch {
            print("Error encoding pet profile: \(error.localizedDescription)")
            completion(error)
        }
    }
    
    // MARK: - Household Management
    
    /// Creates a new household and assigns the current user as owner
    func createHousehold(name: String, completion: @escaping (Result<Household, Error>) -> Void) {
        guard let userId = currentUserId else {
            completion(.failure(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."])))
            return
        }
        
        // Generate a unique invite code
        let inviteCode = generateInviteCode()
        
        var household = Household(
            name: name,
            createdBy: userId,
            memberIds: [userId],
            inviteCode: inviteCode
        )
        
        let householdRef = db.collection("households").document()
        household.id = householdRef.documentID
        
        do {
            try householdRef.setData(from: household) { error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                // Update user's household reference
                self.addHouseholdToUser(householdId: householdRef.documentID, isPrimary: true) { error in
                    if let error = error {
                        completion(.failure(error))
                    } else {
                        completion(.success(household))
                    }
                }
            }
        } catch {
            completion(.failure(error))
        }
    }
    
    /// Fetches a household by ID
    func fetchHousehold(householdId: String, completion: @escaping (Result<Household, Error>) -> Void) {
        let householdRef = db.collection("households").document(householdId)
        
        householdRef.getDocument(as: Household.self) { result in
            completion(result)
        }
    }
    
    /// Fetches all households for the current user
    func fetchUserHouseholds(completion: @escaping (Result<[Household], Error>) -> Void) {
        guard let userId = currentUserId else {
            completion(.failure(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."])))
            return
        }
        
        db.collection("households")
            .whereField("memberIds", arrayContains: userId)
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                let households = snapshot?.documents.compactMap { document -> Household? in
                    try? document.data(as: Household.self)
                } ?? []
                
                completion(.success(households))
            }
    }
    
    /// Fetches all pets for a household
    func fetchHouseholdPets(householdId: String, completion: @escaping (Result<[PetProfile], Error>) -> Void) {
        db.collection("pets")
            .whereField("householdId", isEqualTo: householdId)
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                let pets = snapshot?.documents.compactMap { document -> PetProfile? in
                    try? document.data(as: PetProfile.self)
                } ?? []

                completion(.success(pets))
            }
    }

    /// The authoritative pet count for a household: counts actual pet documents
    /// (the same source `fetchHouseholdPets` lists), NOT the denormalized
    /// `household.petIds` array, which can drift out of sync. Use this for any
    /// pet-count display so the count and the list can never disagree.
    func fetchHouseholdPetCount(householdId: String, completion: @escaping (Int) -> Void) {
        let query = db.collection("pets").whereField("householdId", isEqualTo: householdId)
        query.count.getAggregation(source: .server) { snapshot, error in
            if let snapshot = snapshot {
                DispatchQueue.main.async { completion(snapshot.count.intValue) }
            } else {
                // Fallback to a full read if aggregation is unavailable
                query.getDocuments { snap, _ in
                    DispatchQueue.main.async { completion(snap?.documents.count ?? 0) }
                }
            }
        }
    }

    /// Fetches all human profiles in a household
    func fetchHouseholdMembers(householdId: String, completion: @escaping (Result<[HumanProfile], Error>) -> Void) {
        print("🔍 Fetching household members for: \(householdId)")
        
        db.collection("humanProfiles")
            .whereField("householdId", isEqualTo: householdId)
            .getDocuments { snapshot, error in
                if let error = error {
                    print("❌ Error fetching members: \(error.localizedDescription)")
                    completion(.failure(error))
                    return
                }
                
                print("📊 Query returned \(snapshot?.documents.count ?? 0) humanProfile documents")
                
                let members = snapshot?.documents.compactMap { document -> HumanProfile? in
                    do {
                        let profile = try document.data(as: HumanProfile.self)
                        print("   ✅ Member: \(profile.name) (\(profile.role ?? "no role")) - userId: \(profile.userId ?? "no userId")")
                        return profile
                    } catch {
                        print("   ❌ Failed to decode document \(document.documentID): \(error.localizedDescription)")
                        return nil
                    }
                } ?? []
                
                print("✅ Returning \(members.count) members")
                completion(.success(members))
            }
    }
    
    /// Auto-creates missing HumanProfiles for users in household who don't have one yet
    func createMissingHumanProfiles(householdId: String, completion: @escaping (Error?) -> Void) {
        print("🔧 Auto-creating missing HumanProfiles for household: \(householdId)")
        
        // 1. Get the household to see all memberIds
        db.collection("households").document(householdId).getDocument { snapshot, error in
            if let error = error {
                print("❌ Error fetching household: \(error.localizedDescription)")
                completion(error)
                return
            }
            
            guard let household = try? snapshot?.data(as: Household.self) else {
                completion(NSError(domain: "com.darents.app", code: 404, userInfo: [NSLocalizedDescriptionKey: "Household not found"]))
                return
            }
            
            print("   📋 Household has \(household.memberIds.count) memberIds: \(household.memberIds)")
            
            // 2. Get existing HumanProfiles
            self.db.collection("humanProfiles")
                .whereField("householdId", isEqualTo: householdId)
                .getDocuments { snapshot, error in
                    if let error = error {
                        completion(error)
                        return
                    }
                    
                    let existingUserIds = snapshot?.documents.compactMap { doc -> String? in
                        try? doc.data(as: HumanProfile.self).userId
                    } ?? []
                    
                    print("   📋 Found \(existingUserIds.count) existing HumanProfiles")
                    
                    // 3. Find memberIds without HumanProfiles
                    let missingUserIds = household.memberIds.filter { !existingUserIds.contains($0) }
                    
                    if missingUserIds.isEmpty {
                        print("   ✅ All members have profiles!")
                        completion(nil)
                        return
                    }
                    
                    print("   ⚠️ Found \(missingUserIds.count) members WITHOUT profiles!")
                    print("   🔧 Creating missing profiles...")
                    
                    // 4. Create missing profiles
                    let group = DispatchGroup()
                    var creationError: Error?
                    
                    for userId in missingUserIds {
                        group.enter()
                        
                        // Get user's email to use as default name
                        self.db.collection("users").document(userId).getDocument { userSnapshot, error in
                            let userName: String
                            if let userData = userSnapshot?.data(),
                               let email = userData["email"] as? String {
                                userName = email.components(separatedBy: "@").first ?? "Member"
                            } else {
                                userName = "Member"
                            }
                            
                            let profile = HumanProfile(
                                name: userName,
                                role: "Pet Parent",
                                householdId: householdId,
                                userId: userId
                            )
                            
                            self.saveHumanProfile(profile: profile, householdId: householdId) { error in
                                if let error = error {
                                    print("   ❌ Failed to create profile for \(userId): \(error.localizedDescription)")
                                    creationError = error
                                } else {
                                    print("   ✅ Created profile for \(userName) (\(userId))")
                                }
                                group.leave()
                            }
                        }
                    }
                    
                    group.notify(queue: .main) {
                        completion(creationError)
                    }
                }
        }
    }
    
    /// Backfills householdId for activities that are missing it
    func backfillActivityHouseholdIds(completion: @escaping (Error?) -> Void) {
        guard let userId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "Not authenticated"]))
            return
        }
        
        print("🔧 Backfilling householdId for activities...")
        
        // Get user's households
        fetchUserHouseholds { result in
            switch result {
            case .success(let households):
                guard let primaryHousehold = households.first else {
                    print("   ⚠️ No households found")
                    completion(nil)
                    return
                }
                
                guard let householdId = primaryHousehold.id else {
                    completion(NSError(domain: "com.darents.app", code: 400, userInfo: [NSLocalizedDescriptionKey: "Invalid household"]))
                    return
                }
                
                print("   📋 Using household: \(primaryHousehold.name) (\(householdId))")
                
                // Find activities without householdId
                self.db.collection("activities")
                    .whereField("performedByUserId", isEqualTo: userId)
                    .getDocuments { snapshot, error in
                        if let error = error {
                            completion(error)
                            return
                        }
                        
                        guard let documents = snapshot?.documents else {
                            completion(nil)
                            return
                        }
                        
                        let activitiesNeedingUpdate = documents.filter { doc in
                            let data = doc.data()
                            return data["householdId"] == nil || (data["householdId"] as? String)?.isEmpty == true
                        }
                        
                        if activitiesNeedingUpdate.isEmpty {
                            print("   ✅ All activities already have householdId!")
                            completion(nil)
                            return
                        }
                        
                        print("   ⚠️ Found \(activitiesNeedingUpdate.count) activities WITHOUT householdId")
                        print("   🔧 Updating activities...")
                        
                        let group = DispatchGroup()
                        var updateError: Error?
                        
                        for doc in activitiesNeedingUpdate {
                            group.enter()
                            doc.reference.updateData(["householdId": householdId]) { error in
                                if let error = error {
                                    print("   ❌ Failed to update \(doc.documentID): \(error.localizedDescription)")
                                    updateError = error
                                } else {
                                    print("   ✅ Updated activity \(doc.documentID)")
                                }
                                group.leave()
                            }
                        }
                        
                        group.notify(queue: .main) {
                            if updateError == nil {
                                print("   ✅ Successfully backfilled \(activitiesNeedingUpdate.count) activities!")
                            }
                            completion(updateError)
                        }
                    }
                
            case .failure(let error):
                completion(error)
            }
        }
    }
    
    /// Adds a pet to a household
    func addPetToHousehold(pet: PetProfile, householdId: String, completion: @escaping (Error?) -> Void) {
        guard currentUserId != nil else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        var updatedPet = pet
        updatedPet.householdId = householdId
        
        let petRef = db.collection("pets").document()
        updatedPet.id = petRef.documentID
        
        do {
            try petRef.setData(from: updatedPet) { error in
                if let error = error {
                    completion(error)
                    return
                }
                
                // Update household's petIds array
                let householdRef = self.db.collection("households").document(householdId)
                householdRef.updateData([
                    "petIds": FieldValue.arrayUnion([petRef.documentID])
                ]) { error in
                    completion(error)
                }
            }
        } catch {
            completion(error)
        }
    }
    
    /// Creates or updates a human profile
    func saveHumanProfile(profile: HumanProfile, householdId: String, completion: @escaping (Error?) -> Void) {
        var updatedProfile = profile
        
        let profileRef: DocumentReference
        if let profileId = profile.id {
            profileRef = db.collection("humanProfiles").document(profileId)
        } else {
            profileRef = db.collection("humanProfiles").document()
            updatedProfile.id = profileRef.documentID
        }
        
        do {
            try profileRef.setData(from: updatedProfile, merge: true) { error in
                completion(error)
            }
        } catch {
            completion(error)
        }
    }
    
    /// Generates a unique invite code for households
    private func generateInviteCode() -> String {
        let characters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        return String((0..<6).map { _ in characters.randomElement()! })
    }
    
    /// Adds a household reference to the current user
    private func addHouseholdToUser(householdId: String, isPrimary: Bool, completion: @escaping (Error?) -> Void) {
        guard let userId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        let userRef = db.collection("users").document(userId)
        
        // First check if the document exists
        userRef.getDocument { snapshot, error in
            if let error = error {
                completion(error)
                return
            }
            
            if snapshot?.exists == true {
                // Document exists, use updateData
                var updateData: [String: Any] = [
                    "householdIds": FieldValue.arrayUnion([householdId])
                ]
                
                if isPrimary {
                    updateData["primaryHouseholdId"] = householdId
                }
                
                userRef.updateData(updateData) { error in
                    completion(error)
                }
            } else {
                // Document doesn't exist, create it
                print("📝 User document doesn't exist, creating it")
                
                guard let userEmail = self.currentUserEmail else {
                    completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "Could not get user email."]))
                    return
                }
                
                let userData: [String: Any] = [
                    "email": userEmail,
                    "householdIds": [householdId],
                    "primaryHouseholdId": isPrimary ? householdId : NSNull()
                ]
                
                userRef.setData(userData, merge: true) { error in
                    completion(error)
                }
            }
        }
    }
    
    /// Join a household using an invite code
    func joinHousehold(inviteCode: String, completion: @escaping (Result<Household, Error>) -> Void) {
        guard let userId = currentUserId else {
            completion(.failure(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."])))
            return
        }
        
        db.collection("households")
            .whereField("inviteCode", isEqualTo: inviteCode)
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                guard let document = snapshot?.documents.first,
                      var household = try? document.data(as: Household.self) else {
                    completion(.failure(NSError(domain: "com.darents.app", code: 404, userInfo: [NSLocalizedDescriptionKey: "Household not found."])))
                    return
                }
                
                // Add user to household members
                let householdRef = self.db.collection("households").document(document.documentID)
                householdRef.updateData([
                    "memberIds": FieldValue.arrayUnion([userId])
                ]) { error in
                    if let error = error {
                        completion(.failure(error))
                        return
                    }
                    
                    // Check if user has a primary household
                    self.fetchUserData(userId: userId) { userProfile, _, _ in
                        let shouldSetAsPrimary = userProfile?.primaryHouseholdId == nil
                        
                        print("🏠 Setting joined household as primary: \(shouldSetAsPrimary)")
                        
                        // Add household to user (set as primary if they don't have one)
                        self.addHouseholdToUser(householdId: document.documentID, isPrimary: shouldSetAsPrimary) { error in
                            if let error = error {
                                completion(.failure(error))
                            } else {
                                household.memberIds.append(userId)
                                completion(.success(household))
                            }
                        }
                    }
                }
            }
    }
    
    /// Set a household as the user's primary household
    func setPrimaryHousehold(householdId: String, completion: @escaping (Error?) -> Void) {
        guard let userId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        print("🏠 FirebaseManager.setPrimaryHousehold called")
        print("   - User ID: '\(userId)'")
        print("   - Household ID: '\(householdId)'")
        
        let userRef = db.collection("users").document(userId)
        
        // Verify user is a member of this household first
        userRef.getDocument { snapshot, error in
            if let error = error {
                completion(error)
                return
            }
            
            guard let userData = snapshot?.data(),
                  let householdIds = userData["householdIds"] as? [String],
                  householdIds.contains(householdId) else {
                completion(NSError(domain: "com.darents.app", code: 403, userInfo: [NSLocalizedDescriptionKey: "User is not a member of this household."]))
                return
            }
            
            // Set as primary
            userRef.updateData(["primaryHouseholdId": householdId]) { error in
                if let error = error {
                    print("❌ Error setting primary household: \(error.localizedDescription)")
                } else {
                    print("✅ Primary household set successfully")
                }
                completion(error)
            }
        }
    }
    
    /// Leave a household
    func leaveHousehold(householdId: String, completion: @escaping (Error?) -> Void) {
        guard let userId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        print("🚪 FirebaseManager.leaveHousehold called")
        print("   - User ID: '\(userId)'")
        print("   - Household ID: '\(householdId)'")
        
        // First check if user is the creator
        db.collection("households").document(householdId).getDocument { [weak self] snapshot, error in
            guard let self = self else { return }
            
            if let error = error {
                print("❌ Error fetching household: \(error.localizedDescription)")
                completion(error)
                return
            }
            
            guard let household = try? snapshot?.data(as: Household.self) else {
                completion(NSError(domain: "com.darents.app", code: 404, userInfo: [NSLocalizedDescriptionKey: "Household not found."]))
                return
            }
            
            // Check if user is the creator
            if household.createdBy == userId {
                // Creator is leaving - need to transfer ownership or delete household
                if household.memberIds.count > 1 {
                    // Transfer ownership to another member
                    let newCreator = household.memberIds.first { $0 != userId }!
                    print("👑 Transferring household ownership to: \(newCreator)")
                    
                    // Update household with new creator and remove leaving user
                    self.db.collection("households").document(householdId).updateData([
                        "createdBy": newCreator,
                        "memberIds": FieldValue.arrayRemove([userId])
                    ]) { error in
                        if let error = error {
                            print("❌ Error transferring ownership: \(error.localizedDescription)")
                            completion(error)
                            return
                        }
                        
                        // Remove household from user
                        self.removeHouseholdFromUser(householdId: householdId, completion: completion)
                    }
                } else {
                    // Last member - delete household entirely
                    print("🗑️ Last member leaving - deleting household")
                    self.deleteHousehold(householdId: householdId, completion: completion)
                }
            } else {
                // Regular member leaving
                print("👋 Regular member leaving household")
                
                // Remove user from household members
                self.db.collection("households").document(householdId).updateData([
                    "memberIds": FieldValue.arrayRemove([userId])
                ]) { error in
                    if let error = error {
                        print("❌ Error removing member: \(error.localizedDescription)")
                        completion(error)
                        return
                    }
                    
                    // Remove household from user
                    self.removeHouseholdFromUser(householdId: householdId, completion: completion)
                }
            }
        }
    }
    
    /// Remove household reference from user document
    private func removeHouseholdFromUser(householdId: String, completion: @escaping (Error?) -> Void) {
        guard let userId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        let userRef = db.collection("users").document(userId)
        
        // First get the user document to check if this is their primary household
        userRef.getDocument { snapshot, error in
            if let error = error {
                completion(error)
                return
            }
            
            guard let userData = snapshot?.data(),
                  let primaryHouseholdId = userData["primaryHouseholdId"] as? String else {
                // No primary household set, just remove from array
                userRef.updateData([
                    "householdIds": FieldValue.arrayRemove([householdId])
                ]) { error in
                    if let error = error {
                        print("❌ Error removing household from user: \(error.localizedDescription)")
                    } else {
                        print("✅ Household removed from user successfully")
                    }
                    completion(error)
                }
                return
            }
            
            var updateData: [String: Any] = [
                "householdIds": FieldValue.arrayRemove([householdId])
            ]
            
            // If leaving primary household, need to set a new primary or clear it
            if primaryHouseholdId == householdId {
                print("⚠️ Leaving primary household - clearing primary household")
                updateData["primaryHouseholdId"] = FieldValue.delete()
                
                // Optionally: Set a new primary if user has other households
                // This would require fetching the updated householdIds array
            }
            
            userRef.updateData(updateData) { error in
                if let error = error {
                    print("❌ Error removing household from user: \(error.localizedDescription)")
                } else {
                    print("✅ Household removed from user successfully")
                }
                completion(error)
            }
        }
    }
    
    /// Delete a household (when last member leaves or creator explicitly deletes)
    private func deleteHousehold(householdId: String, completion: @escaping (Error?) -> Void) {
        let householdRef = db.collection("households").document(householdId)
        
        // In a production app, you'd also want to:
        // 1. Delete all pets in the household
        // 2. Delete all activities in the household
        // 3. Delete all human profiles for the household
        // For now, we'll just delete the household document
        
        householdRef.delete { error in
            if let error = error {
                print("❌ Error deleting household: \(error.localizedDescription)")
            } else {
                print("✅ Household deleted successfully")
            }
            completion(error)
        }
    }
    
    /// Delete a household completely (creator only) - removes all data and all members
    func deleteHouseholdCompletely(householdId: String, completion: @escaping (Error?) -> Void) {
        guard let userId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        print("🗑️ FirebaseManager.deleteHouseholdCompletely called")
        print("   - User ID: '\(userId)'")
        print("   - Household ID: '\(householdId)'")
        
        // First verify the user is the creator
        db.collection("households").document(householdId).getDocument { [weak self] snapshot, error in
            guard let self = self else { return }
            
            if let error = error {
                print("❌ Error fetching household: \(error.localizedDescription)")
                completion(error)
                return
            }
            
            guard let household = try? snapshot?.data(as: Household.self) else {
                completion(NSError(domain: "com.darents.app", code: 404, userInfo: [NSLocalizedDescriptionKey: "Household not found."]))
                return
            }
            
            // Verify user is the creator
            guard household.createdBy == userId else {
                completion(NSError(domain: "com.darents.app", code: 403, userInfo: [NSLocalizedDescriptionKey: "Only the household creator can delete it."]))
                return
            }
            
            print("✅ User verified as household creator, proceeding with deletion")
            
            // Use a dispatch group to coordinate multiple async operations
            let group = DispatchGroup()
            var deletionError: Error?
            
            // 1. Delete all pets in the household
            group.enter()
            self.db.collection("pets")
                .whereField("householdId", isEqualTo: householdId)
                .getDocuments { snapshot, error in
                    if let error = error {
                        print("⚠️ Error fetching pets: \(error.localizedDescription)")
                        deletionError = error
                        group.leave()
                        return
                    }
                    
                    let petCount = snapshot?.documents.count ?? 0
                    print("🐾 Found \(petCount) pets to delete")
                    
                    if petCount == 0 {
                        group.leave()
                        return
                    }
                    
                    let petGroup = DispatchGroup()
                    snapshot?.documents.forEach { document in
                        petGroup.enter()
                        document.reference.delete { error in
                            if let error = error {
                                print("⚠️ Error deleting pet \(document.documentID): \(error.localizedDescription)")
                                deletionError = error
                            } else {
                                print("✅ Deleted pet \(document.documentID)")
                            }
                            petGroup.leave()
                        }
                    }
                    
                    petGroup.notify(queue: .main) {
                        group.leave()
                    }
                }
            
            // 2. Delete all activities in the household
            group.enter()
            self.db.collection("activities")
                .whereField("householdId", isEqualTo: householdId)
                .getDocuments { snapshot, error in
                    if let error = error {
                        print("⚠️ Error fetching activities: \(error.localizedDescription)")
                        deletionError = error
                        group.leave()
                        return
                    }
                    
                    let activityCount = snapshot?.documents.count ?? 0
                    print("📋 Found \(activityCount) activities to delete")
                    
                    if activityCount == 0 {
                        group.leave()
                        return
                    }
                    
                    let activityGroup = DispatchGroup()
                    snapshot?.documents.forEach { document in
                        activityGroup.enter()
                        document.reference.delete { error in
                            if let error = error {
                                print("⚠️ Error deleting activity \(document.documentID): \(error.localizedDescription)")
                                deletionError = error
                            } else {
                                print("✅ Deleted activity \(document.documentID)")
                            }
                            activityGroup.leave()
                        }
                    }
                    
                    activityGroup.notify(queue: .main) {
                        group.leave()
                    }
                }
            
            // 3. Delete all human profiles in the household
            group.enter()
            self.db.collection("humanProfiles")
                .whereField("householdId", isEqualTo: householdId)
                .getDocuments { snapshot, error in
                    if let error = error {
                        print("⚠️ Error fetching human profiles: \(error.localizedDescription)")
                        deletionError = error
                        group.leave()
                        return
                    }
                    
                    let profileCount = snapshot?.documents.count ?? 0
                    print("👤 Found \(profileCount) human profiles to delete")
                    
                    if profileCount == 0 {
                        group.leave()
                        return
                    }
                    
                    let profileGroup = DispatchGroup()
                    snapshot?.documents.forEach { document in
                        profileGroup.enter()
                        document.reference.delete { error in
                            if let error = error {
                                print("⚠️ Error deleting human profile \(document.documentID): \(error.localizedDescription)")
                                deletionError = error
                            } else {
                                print("✅ Deleted human profile \(document.documentID)")
                            }
                            profileGroup.leave()
                        }
                    }
                    
                    profileGroup.notify(queue: .main) {
                        group.leave()
                    }
                }
            
            // 4. Remove household from all member user documents
            group.enter()
            let memberIds = household.memberIds
            print("👥 Removing household from \(memberIds.count) user documents")
            
            let memberGroup = DispatchGroup()
            for memberId in memberIds {
                memberGroup.enter()
                let userRef = self.db.collection("users").document(memberId)
                
                userRef.getDocument { snapshot, error in
                    if let error = error {
                        print("⚠️ Error fetching user \(memberId): \(error.localizedDescription)")
                        deletionError = error
                        memberGroup.leave()
                        return
                    }
                    
                    guard let userData = snapshot?.data() else {
                        memberGroup.leave()
                        return
                    }
                    
                    var updateData: [String: Any] = [
                        "householdIds": FieldValue.arrayRemove([householdId])
                    ]
                    
                    // Clear primary household if this was it
                    if let primaryHouseholdId = userData["primaryHouseholdId"] as? String,
                       primaryHouseholdId == householdId {
                        updateData["primaryHouseholdId"] = FieldValue.delete()
                    }
                    
                    userRef.updateData(updateData) { error in
                        if let error = error {
                            print("⚠️ Error updating user \(memberId): \(error.localizedDescription)")
                            deletionError = error
                        } else {
                            print("✅ Removed household from user \(memberId)")
                        }
                        memberGroup.leave()
                    }
                }
            }
            
            memberGroup.notify(queue: .main) {
                group.leave()
            }
            
            // 5. Finally, delete the household document itself
            group.notify(queue: .main) {
                if let error = deletionError {
                    print("❌ Error during household deletion process: \(error.localizedDescription)")
                    completion(error)
                    return
                }
                
                print("🏠 Deleting household document")
                self.db.collection("households").document(householdId).delete { error in
                    if let error = error {
                        print("❌ Error deleting household document: \(error.localizedDescription)")
                        completion(error)
                    } else {
                        print("✅ Household deleted completely!")
                        completion(nil)
                    }
                }
            }
        }
    }
    
    /// Updates household settings
    func updateHouseholdSettings(householdId: String, settings: HouseholdSettings, completion: @escaping (Error?) -> Void) {
        let householdRef = db.collection("households").document(householdId)
        
        do {
            let settingsData = try JSONEncoder().encode(settings)
            guard let settingsDict = try JSONSerialization.jsonObject(with: settingsData) as? [String: Any] else {
                completion(NSError(domain: "com.darents.app", code: 500, userInfo: [NSLocalizedDescriptionKey: "Failed to encode settings."]))
                return
            }
            
            householdRef.updateData(["settings": settingsDict]) { error in
                completion(error)
            }
        } catch {
            completion(error)
        }
    }
    
    /// Fetches all activities for a household
    func fetchHouseholdActivities(householdId: String, limit: Int = 50, completion: @escaping (Result<[ActivityLog], Error>) -> Void) {
        print("🔥 FirebaseManager.fetchHouseholdActivities called")
        print("   - Household ID: '\(householdId)'")
        print("   - Limit: \(limit)")
        
        // First, try a simple query without ordering to see if that's the issue
        db.collection("activities")
            .whereField("householdId", isEqualTo: householdId)
            .getDocuments { snapshot, error in
                if let error = error {
                    print("❌ FirebaseManager: Error fetching activities (simple query): \(error.localizedDescription)")
                    
                    // If simple query fails, return the error
                    completion(.failure(error))
                    return
                }
                
                print("🔥 FirebaseManager: Simple query completed")
                print("   - Documents returned: \(snapshot?.documents.count ?? 0)")
                
                // Debug each document
                snapshot?.documents.forEach { doc in
                    print("   📄 Document ID: \(doc.documentID)")
                    let data = doc.data()
                    print("      - householdId: \(data["householdId"] ?? "nil")")
                    print("      - petId: \(data["petId"] ?? "nil")")
                    print("      - type: \(data["type"] ?? "nil")")
                    print("      - timestamp: \(data["timestamp"] ?? "nil")")
                }
                
                let activities = snapshot?.documents.compactMap { document -> ActivityLog? in
                    do {
                        let activity = try document.data(as: ActivityLog.self)
                        print("   ✅ Successfully decoded activity: \(activity.type.rawValue)")
                        return activity
                    } catch {
                        print("   ❌ Failed to decode document \(document.documentID): \(error.localizedDescription)")
                        return nil
                    }
                } ?? []
                
                // Sort manually in Swift instead of using Firestore ordering
                let sortedActivities = activities.sorted { $0.timestamp > $1.timestamp }
                let limitedActivities = Array(sortedActivities.prefix(limit))
                
                print("🔥 FirebaseManager: Returning \(limitedActivities.count) activities (sorted and limited)")
                completion(.success(limitedActivities))
            }
    }
    
    /// Creates an activity log for a household
    func createHouseholdActivity(activity: ActivityLog, householdId: String, completion: @escaping (Error?) -> Void) {
        guard let userId = currentUserId else {
            print("❌ FirebaseManager.createHouseholdActivity: No current user")
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        print("🔥 FirebaseManager.createHouseholdActivity called")
        print("   - User ID: '\(userId)'")
        print("   - Household ID: '\(householdId)'")
        print("   - Activity type: \(activity.type.rawValue)")
        print("   - Pet ID: '\(activity.petId)'")
        print("   - Timestamp: \(activity.timestamp)")
        
        var updatedActivity = activity
        updatedActivity.householdId = householdId
        updatedActivity.performedByUserId = userId
        
        print("🔥 Updated activity before save:")
        print("   - householdId: '\(updatedActivity.householdId ?? "nil")'")
        print("   - performedByUserId: '\(updatedActivity.performedByUserId ?? "nil")'")
        
        let activityRef = db.collection("activities").document()
        print("🔥 Creating document with ID: \(activityRef.documentID)")
        
        do {
            try activityRef.setData(from: updatedActivity) { error in
                if let error = error {
                    print("❌ FirebaseManager: Error saving activity: \(error.localizedDescription)")
                    completion(error)
                } else {
                    print("✅ FirebaseManager: Activity saved successfully!")
                    print("   - Document ID: \(activityRef.documentID)")
                    
                    // Verify the document was created
                    activityRef.getDocument { snapshot, error in
                        if let error = error {
                            print("⚠️ Could not verify saved document: \(error.localizedDescription)")
                        } else if let data = snapshot?.data() {
                            print("✅ Verified document exists with data:")
                            print("   - householdId: \(data["householdId"] ?? "nil")")
                            print("   - petId: \(data["petId"] ?? "nil")")
                            print("   - type: \(data["type"] ?? "nil")")
                        } else {
                            print("⚠️ Document saved but cannot be read back")
                        }
                    }
                    
                    // Also create a feed post so the activity appears in the household feed
                    self.createFeedPostFromActivity(activity: updatedActivity, householdId: householdId)
                    
                    completion(nil)
                }
            }
        } catch {
            print("❌ FirebaseManager: Error encoding activity: \(error.localizedDescription)")
            completion(error)
        }
    }
    
    /// Helper function to create a feed post from an activity
    private func createFeedPostFromActivity(activity: ActivityLog, householdId: String) {
        // Fetch the pet name to include in the feed post
        db.collection("pets").document(activity.petId).getDocument { snapshot, error in
            if let error = error {
                print("⚠️ FirebaseManager: Could not fetch pet for feed post: \(error.localizedDescription)")
                return
            }
            
            guard let data = snapshot?.data(),
                  let petName = data["name"] as? String else {
                print("⚠️ FirebaseManager: Could not get pet name for feed post")
                return
            }
            
            let feedPost = FeedPost(
                petName: petName,
                activityType: activity.type,
                timestamp: activity.timestamp.timeIntervalSince1970,
                notes: activity.notes,
                householdId: householdId  // Include household ID
            )
            
            self.createFeedPost(post: feedPost)
            print("✅ FirebaseManager: Created feed post for activity in household \(householdId)")
        }
    }
    
    /// Updates an existing activity log
    func updateHouseholdActivity(activity: ActivityLog, completion: @escaping (Error?) -> Void) {
        guard let activityId = activity.id else {
            print("❌ FirebaseManager.updateHouseholdActivity: Activity has no ID")
            completion(NSError(domain: "com.darents.app", code: 400, userInfo: [NSLocalizedDescriptionKey: "Activity ID is required."]))
            return
        }
        
        guard let userId = currentUserId else {
            print("❌ FirebaseManager.updateHouseholdActivity: No current user")
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        print("🔥 FirebaseManager.updateHouseholdActivity called")
        print("   - Activity ID: '\(activityId)'")
        print("   - User ID: '\(userId)'")
        print("   - Activity type: \(activity.type.rawValue)")
        
        let activityRef = db.collection("activities").document(activityId)
        
        do {
            try activityRef.setData(from: activity, merge: true) { error in
                if let error = error {
                    print("❌ FirebaseManager: Error updating activity: \(error.localizedDescription)")
                    completion(error)
                } else {
                    print("✅ FirebaseManager: Activity updated successfully!")
                    completion(nil)
                }
            }
        } catch {
            print("❌ FirebaseManager: Error encoding activity: \(error.localizedDescription)")
            completion(error)
        }
    }
    
    /// Deletes an activity log
    func deleteHouseholdActivity(activityId: String, completion: @escaping (Error?) -> Void) {
        guard let userId = currentUserId else {
            print("❌ FirebaseManager.deleteHouseholdActivity: No current user")
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        print("🔥 FirebaseManager.deleteHouseholdActivity called")
        print("   - Activity ID: '\(activityId)'")
        print("   - User ID: '\(userId)'")
        
        let activityRef = db.collection("activities").document(activityId)
        
        activityRef.delete { error in
            if let error = error {
                print("❌ FirebaseManager: Error deleting activity: \(error.localizedDescription)")
                completion(error)
            } else {
                print("✅ FirebaseManager: Activity deleted successfully!")
                completion(nil)
            }
        }
    }
    
    /// Removes a member from a household
    func removeMemberFromHousehold(householdId: String, userId: String, completion: @escaping (Error?) -> Void) {
        // First check if user is trying to remove themselves (should use leaveHousehold instead)
        if userId == currentUserId {
            completion(NSError(domain: "com.darents.app", code: 400, userInfo: [NSLocalizedDescriptionKey: "Use 'Leave Household' to remove yourself."]))
            return
        }
        
        let householdRef = db.collection("households").document(householdId)
        
        householdRef.updateData([
            "memberIds": FieldValue.arrayRemove([userId])
        ]) { error in
            if let error = error {
                completion(error)
                return
            }
            
            // Remove household from user's list
            let userRef = self.db.collection("users").document(userId)
            userRef.updateData([
                "householdIds": FieldValue.arrayRemove([householdId])
            ]) { error in
                if let error = error {
                    completion(error)
                    return
                }
                
                // Also delete the user's human profile for this household
                self.db.collection("humanProfiles")
                    .whereField("householdId", isEqualTo: householdId)
                    .whereField("userId", isEqualTo: userId)
                    .getDocuments { snapshot, error in
                        if let error = error {
                            print("⚠️ Warning: Could not delete human profile: \(error.localizedDescription)")
                        }
                        
                        snapshot?.documents.forEach { document in
                            document.reference.delete()
                        }
                        
                        completion(nil)
                    }
            }
        }
    }
    
    /// Deletes a pet from a household
    func deletePetFromHousehold(petId: String, householdId: String, completion: @escaping (Error?) -> Void) {
        let petRef = db.collection("pets").document(petId)
        
        // Delete the pet document
        petRef.delete { error in
            if let error = error {
                completion(error)
                return
            }
            
            // Remove pet from household's petIds array
            let householdRef = self.db.collection("households").document(householdId)
            householdRef.updateData([
                "petIds": FieldValue.arrayRemove([petId])
            ]) { error in
                if let error = error {
                    print("⚠️ Warning: Could not update household petIds: \(error.localizedDescription)")
                }
                
                // Optionally: Delete all activities for this pet
                self.db.collection("activities")
                    .whereField("petId", isEqualTo: petId)
                    .getDocuments { snapshot, error in
                        if let error = error {
                            print("⚠️ Warning: Could not fetch pet activities: \(error.localizedDescription)")
                        }
                        
                        snapshot?.documents.forEach { document in
                            document.reference.delete()
                        }
                        
                        completion(nil)
                    }
            }
        }
    }
    
    /// Updates a pet's information
    func updatePet(pet: PetProfile, completion: @escaping (Error?) -> Void) {
        guard let petId = pet.id else {
            completion(NSError(domain: "com.darents.app", code: 400, userInfo: [NSLocalizedDescriptionKey: "Pet ID is required."]))
            return
        }
        
        let petRef = db.collection("pets").document(petId)
        
        do {
            try petRef.setData(from: pet, merge: true) { error in
                completion(error)
            }
        } catch {
            completion(error)
        }
    }
    
    // MARK: - Friend Management
    
    /// Send a friend request to another user
    func sendFriendRequest(toUserId: String, completion: @escaping (Error?) -> Void) {
        guard let currentUserId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        // Check if already friends
        checkIfFriends(userId: toUserId) { result in
            switch result {
            case .success(let areFriends):
                if areFriends {
                    completion(NSError(domain: "com.darents.app", code: 400, userInfo: [NSLocalizedDescriptionKey: "Already friends with this user."]))
                    return
                }
                
                // Check if request already exists
                self.db.collection("friendRequests")
                    .whereField("fromUserId", isEqualTo: currentUserId)
                    .whereField("toUserId", isEqualTo: toUserId)
                    .whereField("status", isEqualTo: "pending")
                    .getDocuments { snapshot, error in
                        if let error = error {
                            completion(error)
                            return
                        }
                        
                        if let documents = snapshot?.documents, !documents.isEmpty {
                            completion(NSError(domain: "com.darents.app", code: 400, userInfo: [NSLocalizedDescriptionKey: "Friend request already sent."]))
                            return
                        }
                        
                        // Create new friend request
                        let request = FriendRequest(fromUserId: currentUserId, toUserId: toUserId)
                        let requestRef = self.db.collection("friendRequests").document()
                        
                        do {
                            try requestRef.setData(from: request) { error in
                                completion(error)
                            }
                        } catch {
                            completion(error)
                        }
                    }
                
            case .failure(let error):
                completion(error)
            }
        }
    }
    
    /// Accept a friend request
    func acceptFriendRequest(requestId: String, completion: @escaping (Error?) -> Void) {
        let requestRef = db.collection("friendRequests").document(requestId)
        
        requestRef.getDocument { snapshot, error in
            if let error = error {
                completion(error)
                return
            }
            
            guard let request = try? snapshot?.data(as: FriendRequest.self) else {
                completion(NSError(domain: "com.darents.app", code: 404, userInfo: [NSLocalizedDescriptionKey: "Friend request not found."]))
                return
            }
            
            // Create friendship
            let friendship = Friendship(user1Id: request.fromUserId, user2Id: request.toUserId)
            let friendshipRef = self.db.collection("friendships").document()
            
            do {
                try friendshipRef.setData(from: friendship) { error in
                    if let error = error {
                        completion(error)
                        return
                    }
                    
                    // Update request status to accepted
                    requestRef.updateData(["status": "accepted"]) { error in
                        completion(error)
                    }
                }
            } catch {
                completion(error)
            }
        }
    }
    
    /// Decline a friend request
    func declineFriendRequest(requestId: String, completion: @escaping (Error?) -> Void) {
        db.collection("friendRequests").document(requestId).updateData(["status": "declined"]) { error in
            completion(error)
        }
    }
    
    /// Fetch pending friend requests (received)
    func fetchPendingFriendRequests(completion: @escaping (Result<[FriendRequest], Error>) -> Void) {
        guard let currentUserId = currentUserId else {
            completion(.failure(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."])))
            return
        }
        
        db.collection("friendRequests")
            .whereField("toUserId", isEqualTo: currentUserId)
            .whereField("status", isEqualTo: "pending")
            .order(by: "timestamp", descending: true)
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                let requests = snapshot?.documents.compactMap { doc -> FriendRequest? in
                    try? doc.data(as: FriendRequest.self)
                } ?? []
                
                completion(.success(requests))
            }
    }
    
    /// Fetch sent friend requests (sent by current user)
    func fetchSentFriendRequests(completion: @escaping (Result<[FriendRequest], Error>) -> Void) {
        guard let currentUserId = currentUserId else {
            completion(.failure(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."])))
            return
        }
        
        db.collection("friendRequests")
            .whereField("fromUserId", isEqualTo: currentUserId)
            .whereField("status", isEqualTo: "pending")
            .order(by: "timestamp", descending: true)
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                let requests = snapshot?.documents.compactMap { doc -> FriendRequest? in
                    try? doc.data(as: FriendRequest.self)
                } ?? []
                
                completion(.success(requests))
            }
    }
    
    /// Fetch friends list
    func fetchFriends(completion: @escaping (Result<[String], Error>) -> Void) {
        guard let currentUserId = currentUserId else {
            completion(.failure(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."])))
            return
        }
        
        // Query friendships where current user is either user1 or user2
        db.collection("friendships")
            .whereField("user1Id", isEqualTo: currentUserId)
            .getDocuments { snapshot1, error1 in
                if let error = error1 {
                    completion(.failure(error))
                    return
                }
                
                let friends1 = snapshot1?.documents.compactMap { doc -> String? in
                    try? doc.data(as: Friendship.self).user2Id
                } ?? []
                
                self.db.collection("friendships")
                    .whereField("user2Id", isEqualTo: currentUserId)
                    .getDocuments { snapshot2, error2 in
                        if let error = error2 {
                            completion(.failure(error))
                            return
                        }
                        
                        let friends2 = snapshot2?.documents.compactMap { doc -> String? in
                            try? doc.data(as: Friendship.self).user1Id
                        } ?? []
                        
                        let allFriends = Array(Set(friends1 + friends2))
                        completion(.success(allFriends))
                    }
            }
    }
    
    /// Check if two users are friends
    func checkIfFriends(userId: String, completion: @escaping (Result<Bool, Error>) -> Void) {
        guard let currentUserId = currentUserId else {
            completion(.failure(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."])))
            return
        }
        
        fetchFriends { result in
            switch result {
            case .success(let friends):
                completion(.success(friends.contains(userId)))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// Remove a friend
    func removeFriend(userId: String, completion: @escaping (Error?) -> Void) {
        guard let currentUserId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        // Find and delete the friendship document
        db.collection("friendships")
            .whereField("user1Id", in: [currentUserId, userId])
            .whereField("user2Id", in: [currentUserId, userId])
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(error)
                    return
                }
                
                guard let document = snapshot?.documents.first else {
                    completion(NSError(domain: "com.darents.app", code: 404, userInfo: [NSLocalizedDescriptionKey: "Friendship not found."]))
                    return
                }
                
                document.reference.delete { error in
                    completion(error)
                }
            }
    }
    
    /// Search for users by email or name
    func searchUsers(query: String, completion: @escaping (Result<[HumanProfile], Error>) -> Void) {
        // Search in humanProfiles by name
        db.collection("humanProfiles")
            .whereField("name", isGreaterThanOrEqualTo: query)
            .whereField("name", isLessThanOrEqualTo: query + "\u{f8ff}")
            .limit(to: 20)
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                let profiles = snapshot?.documents.compactMap { doc -> HumanProfile? in
                    try? doc.data(as: HumanProfile.self)
                } ?? []
                
                completion(.success(profiles))
            }
    }
    
    /// Like a post
    func likePost(postId: String, completion: @escaping (Error?) -> Void) {
        guard let currentUserId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        let postRef = db.collection("socialPosts").document(postId)
        
        postRef.updateData([
            "likes": FieldValue.arrayUnion([currentUserId])
        ]) { error in
            completion(error)
        }
    }
    
    /// Unlike a post
    func unlikePost(postId: String, completion: @escaping (Error?) -> Void) {
        guard let currentUserId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        let postRef = db.collection("socialPosts").document(postId)
        
        postRef.updateData([
            "likes": FieldValue.arrayRemove([currentUserId])
        ]) { error in
            completion(error)
        }
    }
    
    // MARK: - Comments
    
    /// Fetch comments for a post
    func fetchComments(postId: String, completion: @escaping (Result<[Comment], Error>) -> Void) {
        db.collection("comments")
            .whereField("postId", isEqualTo: postId)
            .order(by: "timestamp", descending: false)
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                guard let documents = snapshot?.documents else {
                    completion(.success([]))
                    return
                }
                
                let comments = documents.compactMap { doc -> Comment? in
                    try? doc.data(as: Comment.self)
                }
                
                completion(.success(comments))
            }
    }
    
    /// Add a comment to a post
    func addComment(comment: Comment, completion: @escaping (Error?) -> Void) {
        do {
            _ = try db.collection("comments").addDocument(from: comment) { error in
                completion(error)
            }
        } catch {
            completion(error)
        }
    }
    
    /// Delete a comment (only the author or admin can delete)
    func deleteComment(commentId: String, completion: @escaping (Error?) -> Void) {
        guard let currentUserId = currentUserId else {
            completion(NSError(domain: "com.darents.app", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated."]))
            return
        }
        
        let commentRef = db.collection("comments").document(commentId)
        
        // First check if the user owns the comment
        commentRef.getDocument { document, error in
            if let error = error {
                completion(error)
                return
            }
            
            guard let data = document?.data(),
                  let userId = data["userId"] as? String else {
                completion(NSError(domain: "com.darents.app", code: 404, userInfo: [NSLocalizedDescriptionKey: "Comment not found."]))
                return
            }
            
            // Only the comment author can delete
            if userId == currentUserId {
                commentRef.delete { error in
                    completion(error)
                }
            } else {
                completion(NSError(domain: "com.darents.app", code: 403, userInfo: [NSLocalizedDescriptionKey: "You can only delete your own comments."]))
            }
        }
    }
}

