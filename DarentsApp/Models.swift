//
//  Models.swift
//  DarentsApp
//
//  Created by Tia Burton on 1/10/26.
//

import Foundation
import FirebaseFirestoreSwift

// MARK: - Activity Types

enum ActivityType: String, Codable, CaseIterable, Identifiable {
    case walk = "Walk"
    case food = "Food"
    case medication = "Medication"
    case vet = "Vet Visit"
    case grooming = "Grooming"
    case play = "Play Time"
    case other = "Other"
    
    var id: String { self.rawValue }
}

// MARK: - Activity Log

struct ActivityLog: Codable, Identifiable {
    @DocumentID var id: String?
    var type: ActivityType
    var timestamp: Date
    var notes: String
    var petId: String  // Changed from UUID to String to match Firestore document IDs
    var householdId: String?
    var performedByUserId: String?
    
    init(id: String? = nil, type: ActivityType, timestamp: Date, notes: String, petId: String, householdId: String? = nil, performedByUserId: String? = nil) {
        self.id = id
        self.type = type
        self.timestamp = timestamp
        self.notes = notes
        self.petId = petId
        self.householdId = householdId
        self.performedByUserId = performedByUserId
    }
}

// MARK: - Pet Profile

struct PetProfile: Codable, Identifiable, Equatable, Hashable {
    @DocumentID var id: String?
    var name: String
    var species: String
    var breed: String?
    var birthdate: Date?
    var weight: Double?
    var imageURL: String?
    var householdId: String?
    
    init(id: String? = nil, name: String, species: String, breed: String? = nil, birthdate: Date? = nil, weight: Double? = nil, imageURL: String? = nil, householdId: String? = nil) {
        self.id = id
        self.name = name
        self.species = species
        self.breed = breed
        self.birthdate = birthdate
        self.weight = weight
        self.imageURL = imageURL
        self.householdId = householdId
    }
    
    // Manual Hashable implementation to work with @DocumentID
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(name)
        hasher.combine(species)
        hasher.combine(breed)
        hasher.combine(birthdate)
        hasher.combine(weight)
        hasher.combine(imageURL)
        hasher.combine(householdId)
    }
    
    // Manual Equatable implementation to work with @DocumentID
    static func == (lhs: PetProfile, rhs: PetProfile) -> Bool {
        lhs.id == rhs.id &&
        lhs.name == rhs.name &&
        lhs.species == rhs.species &&
        lhs.breed == rhs.breed &&
        lhs.birthdate == rhs.birthdate &&
        lhs.weight == rhs.weight &&
        lhs.imageURL == rhs.imageURL &&
        lhs.householdId == rhs.householdId
    }
}

// MARK: - User Profile

struct UserProfile: Codable, Identifiable {
    @DocumentID var id: String?
    var email: String
    var displayName: String?
    var primaryHouseholdId: String?
    var householdIds: [String]?
    
    init(id: String? = nil, email: String, displayName: String? = nil, primaryHouseholdId: String? = nil, householdIds: [String]? = nil) {
        self.id = id
        self.email = email
        self.displayName = displayName
        self.primaryHouseholdId = primaryHouseholdId
        self.householdIds = householdIds
    }
}

// MARK: - Human Profile

struct HumanProfile: Codable, Identifiable {
    @DocumentID var id: String?
    var name: String
    var role: String? // e.g., "Owner", "Caretaker", "Family Member"
    var householdId: String
    var userId: String?
    
    init(id: String? = nil, name: String, role: String? = nil, householdId: String, userId: String? = nil) {
        self.id = id
        self.name = name
        self.role = role
        self.householdId = householdId
        self.userId = userId
    }
}

// MARK: - Household

struct Household: Codable, Identifiable {
    @DocumentID var id: String?
    var name: String
    var createdBy: String
    var memberIds: [String]
    var petIds: [String]?
    var inviteCode: String
    var settings: HouseholdSettings?
    
    init(id: String? = nil, name: String, createdBy: String, memberIds: [String], petIds: [String]? = nil, inviteCode: String, settings: HouseholdSettings? = nil) {
        self.id = id
        self.name = name
        self.createdBy = createdBy
        self.memberIds = memberIds
        self.petIds = petIds
        self.inviteCode = inviteCode
        self.settings = settings
    }
}

// MARK: - Household Settings

struct HouseholdSettings: Codable {
    var allowMembersToAddPets: Bool
    var allowMembersToInviteOthers: Bool
    var notificationsEnabled: Bool
    
    init(allowMembersToAddPets: Bool = true, allowMembersToInviteOthers: Bool = false, notificationsEnabled: Bool = true) {
        self.allowMembersToAddPets = allowMembersToAddPets
        self.allowMembersToInviteOthers = allowMembersToInviteOthers
        self.notificationsEnabled = notificationsEnabled
    }
}

// MARK: - Feed Post

struct FeedPost: Codable, Identifiable {
    @DocumentID var id: String?
    var petName: String
    var activityType: ActivityType
    var timestamp: Double
    var notes: String
    var householdId: String?  // Added to associate feed posts with households
    
    init(id: String? = nil, petName: String, activityType: ActivityType, timestamp: Double, notes: String, householdId: String? = nil) {
        self.id = id
        self.petName = petName
        self.activityType = activityType
        self.timestamp = timestamp
        self.notes = notes
        self.householdId = householdId
    }
}
// MARK: - Post Audience

enum PostAudience: String, Codable, CaseIterable, Identifiable {
    case household = "Household"
    case friends = "Friends"
    case everyone = "Everyone"
    
    var id: String { self.rawValue }
    
    var title: String { self.rawValue }
    
    var systemImage: String {
        switch self {
        case .household: return "house.fill"
        case .friends: return "person.2.fill"
        case .everyone: return "globe"
        }
    }
}

// MARK: - Social Post

struct SocialPost: Codable, Identifiable {
    @DocumentID var id: String?
    var userId: String
    var householdId: String?
    var audience: PostAudience
    var caption: String?
    var imageURL: String?  // Changed from imageBase64 to imageURL for Firebase Storage
    var timestamp: Double
    var likes: [String]?  // Array of user IDs who liked
    var likeCount: Int { likes?.count ?? 0 }
    
    init(id: String? = nil, userId: String, householdId: String? = nil, audience: PostAudience, caption: String? = nil, imageURL: String? = nil, timestamp: Double, likes: [String]? = nil) {
        self.id = id
        self.userId = userId
        self.householdId = householdId
        self.audience = audience
        self.caption = caption
        self.imageURL = imageURL
        self.timestamp = timestamp
        self.likes = likes
    }
}

// MARK: - Friend Request
enum FriendRequestStatus: String, Codable {
    case pending = "pending"
    case accepted = "accepted"
    case declined = "declined"
}

struct FriendRequest: Codable, Identifiable {
    @DocumentID var id: String?
    var fromUserId: String
    var toUserId: String
    var status: FriendRequestStatus
    var timestamp: Double
    
    init(id: String? = nil, fromUserId: String, toUserId: String, status: FriendRequestStatus = .pending, timestamp: Double = Date().timeIntervalSince1970) {
        self.id = id
        self.fromUserId = fromUserId
        self.toUserId = toUserId
        self.status = status
        self.timestamp = timestamp
    }
}

// MARK: - Friendship

struct Friendship: Codable, Identifiable {
    @DocumentID var id: String?
    var user1Id: String
    var user2Id: String
    var timestamp: Double
    
    init(id: String? = nil, user1Id: String, user2Id: String, timestamp: Double = Date().timeIntervalSince1970) {
        self.id = id
        self.user1Id = user1Id
        self.user2Id = user2Id
        self.timestamp = timestamp
    }
    
    // Helper to check if a user is part of this friendship
    func includes(userId: String) -> Bool {
        return user1Id == userId || user2Id == userId
    }
    
    // Get the other user's ID
    func otherUserId(from userId: String) -> String? {
        if user1Id == userId { return user2Id }
        if user2Id == userId { return user1Id }
        return nil
    }
}

// MARK: - Comment

struct Comment: Codable, Identifiable {
    @DocumentID var id: String?
    var postId: String
    var userId: String
    var text: String
    var timestamp: Double
    
    init(id: String? = nil, postId: String, userId: String, text: String, timestamp: Double = Date().timeIntervalSince1970) {
        self.id = id
        self.postId = postId
        self.userId = userId
        self.text = text
        self.timestamp = timestamp
    }
}


