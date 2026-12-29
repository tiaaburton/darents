//
//  DataLayer.swift
//  DarentsApp
//
//  Testability seam: a protocol over the app's data operations so business
//  logic can be unit-tested against a mock instead of live Firebase, plus the
//  single-source-of-truth use-case for a household's dogs.
//

import SwiftUI

// MARK: - Data Provider Seam

/// The data operations the app depends on, abstracted so they can be mocked in
/// tests. `FirebaseManager` is the production implementation; tests inject a mock.
///
/// Migration is incremental: views are moved from `FirebaseManager.shared` to an
/// injected `DataProviding` as each feature phase touches them.
protocol DataProviding: AnyObject {
    // User & household
    func fetchUserData(userId: String, completion: @escaping (UserProfile?, [PetProfile]?, Error?) -> Void)
    func fetchHousehold(householdId: String, completion: @escaping (Result<Household, Error>) -> Void)
    func fetchUserHouseholds(completion: @escaping (Result<[Household], Error>) -> Void)
    func fetchHouseholdMembers(householdId: String, completion: @escaping (Result<[HumanProfile], Error>) -> Void)
    func updateHouseholdSettings(householdId: String, settings: HouseholdSettings, completion: @escaping (Error?) -> Void)

    // Pets
    func fetchHouseholdPets(householdId: String, completion: @escaping (Result<[PetProfile], Error>) -> Void)
    func fetchHouseholdPetCount(householdId: String, completion: @escaping (Int) -> Void)
    func addPetToHousehold(pet: PetProfile, householdId: String, completion: @escaping (Error?) -> Void)
    func updatePet(pet: PetProfile, completion: @escaping (Error?) -> Void)
    func deletePetFromHousehold(petId: String, householdId: String, completion: @escaping (Error?) -> Void)

    // Activities
    func fetchHouseholdActivities(householdId: String, limit: Int, completion: @escaping (Result<[ActivityLog], Error>) -> Void)
    func createHouseholdActivity(activity: ActivityLog, householdId: String, completion: @escaping (Error?) -> Void)
    func updateHouseholdActivity(activity: ActivityLog, completion: @escaping (Error?) -> Void)
    func deleteHouseholdActivity(activityId: String, completion: @escaping (Error?) -> Void)
}

// FirebaseManager already implements every method above with matching
// signatures, so it conforms with no additional code.
extension FirebaseManager: DataProviding {}

// MARK: - Dependency Injection (SwiftUI environment)

private struct DataProviderKey: EnvironmentKey {
    static var defaultValue: DataProviding { FirebaseManager.shared }
}

extension EnvironmentValues {
    /// The app's data layer. Defaults to `FirebaseManager.shared`; override in
    /// tests or previews via `.environment(\.dataProvider, MockDataProvider())`.
    var dataProvider: DataProviding {
        get { self[DataProviderKey.self] }
        set { self[DataProviderKey.self] = newValue }
    }
}

// MARK: - Dogs Single Source of Truth

/// The result of loading a household's dogs. `count` is derived from the same
/// list the UI renders, so a count can never disagree with the list it labels.
struct DogsResult: Equatable {
    let dogs: [PetProfile]
    var count: Int { dogs.count }
}

/// Single source of truth for "the dogs": the pets of the user's **primary
/// household** (the agreed SSOT). Both the list and any count come from one
/// fetch, so the Dogs tab, the Track switcher and the household cards can't drift.
final class DogsSource {
    private let provider: DataProviding

    init(provider: DataProviding) {
        self.provider = provider
    }

    /// Loads the dogs for a household. The count is `dogs.count` — never a
    /// separate denormalized field.
    func loadDogs(householdId: String, completion: @escaping (Result<DogsResult, Error>) -> Void) {
        provider.fetchHouseholdPets(householdId: householdId) { result in
            completion(result.map { DogsResult(dogs: $0) })
        }
    }
}
