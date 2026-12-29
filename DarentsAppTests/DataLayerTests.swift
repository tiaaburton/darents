//
//  DataLayerTests.swift
//  DarentsAppTests
//
//  Tests the data-provider seam and the dogs single-source-of-truth use-case.
//

import XCTest
import SwiftUI
@testable import DarentsApp

enum MockDataError: Error { case notStubbed }

/// In-memory `DataProviding` for tests. Stock `pets` / `petsError`, then assert
/// on the use-cases that consume them. Unstubbed methods fail loudly.
final class MockDataProvider: DataProviding {
    var pets: [PetProfile] = []
    var petsError: Error?
    var petCount: Int = 0
    private(set) var fetchHouseholdPetsCallCount = 0

    func fetchHouseholdPets(householdId: String, completion: @escaping (Result<[PetProfile], Error>) -> Void) {
        fetchHouseholdPetsCallCount += 1
        if let petsError { completion(.failure(petsError)) } else { completion(.success(pets)) }
    }

    func fetchHouseholdPetCount(householdId: String, completion: @escaping (Int) -> Void) {
        completion(petCount)
    }

    // Unstubbed surface — fail if a test path reaches these unexpectedly.
    func fetchUserData(userId: String, completion: @escaping (UserProfile?, [PetProfile]?, Error?) -> Void) { completion(nil, nil, MockDataError.notStubbed) }
    func fetchHousehold(householdId: String, completion: @escaping (Result<Household, Error>) -> Void) { completion(.failure(MockDataError.notStubbed)) }
    func fetchUserHouseholds(completion: @escaping (Result<[Household], Error>) -> Void) { completion(.failure(MockDataError.notStubbed)) }
    func fetchHouseholdMembers(householdId: String, completion: @escaping (Result<[HumanProfile], Error>) -> Void) { completion(.failure(MockDataError.notStubbed)) }
    func updateHouseholdSettings(householdId: String, settings: HouseholdSettings, completion: @escaping (Error?) -> Void) { completion(MockDataError.notStubbed) }
    func addPetToHousehold(pet: PetProfile, householdId: String, completion: @escaping (Error?) -> Void) { completion(MockDataError.notStubbed) }
    func updatePet(pet: PetProfile, completion: @escaping (Error?) -> Void) { completion(MockDataError.notStubbed) }
    func deletePetFromHousehold(petId: String, householdId: String, completion: @escaping (Error?) -> Void) { completion(MockDataError.notStubbed) }
    func fetchHouseholdActivities(householdId: String, limit: Int, completion: @escaping (Result<[ActivityLog], Error>) -> Void) { completion(.success([])) }
    func createHouseholdActivity(activity: ActivityLog, householdId: String, completion: @escaping (Error?) -> Void) { completion(nil) }
    func updateHouseholdActivity(activity: ActivityLog, completion: @escaping (Error?) -> Void) { completion(nil) }
    func deleteHouseholdActivity(activityId: String, completion: @escaping (Error?) -> Void) { completion(nil) }
}

final class DogsSourceTests: XCTestCase {

    private func makePet(_ id: String, _ name: String) -> PetProfile {
        PetProfile(id: id, name: name, species: "Dog", breed: "Alaskan Malamute")
    }

    func testCountIsDerivedFromTheSameListItLabels() {
        let mock = MockDataProvider()
        mock.pets = [makePet("1", "Theo")]
        let sut = DogsSource(provider: mock)

        let exp = expectation(description: "load")
        sut.loadDogs(householdId: "h1") { result in
            guard case .success(let dogs) = result else { return XCTFail("expected success") }
            XCTAssertEqual(dogs.count, 1)
            XCTAssertEqual(dogs.count, dogs.dogs.count, "count must derive from the list, not a separate source")
            XCTAssertEqual(dogs.dogs.first?.name, "Theo")
            exp.fulfill()
        }
        wait(for: [exp], timeout: 1)
        XCTAssertEqual(mock.fetchHouseholdPetsCallCount, 1)
    }

    func testEmptyHouseholdReportsZero() {
        let mock = MockDataProvider()
        mock.pets = []
        let sut = DogsSource(provider: mock)

        let exp = expectation(description: "load")
        sut.loadDogs(householdId: "h1") { result in
            guard case .success(let dogs) = result else { return XCTFail("expected success") }
            XCTAssertEqual(dogs.count, 0)
            XCTAssertTrue(dogs.dogs.isEmpty)
            exp.fulfill()
        }
        wait(for: [exp], timeout: 1)
    }

    func testErrorPropagates() {
        let mock = MockDataProvider()
        mock.petsError = MockDataError.notStubbed
        let sut = DogsSource(provider: mock)

        let exp = expectation(description: "load")
        sut.loadDogs(householdId: "h1") { result in
            guard case .failure = result else { return XCTFail("expected failure") }
            exp.fulfill()
        }
        wait(for: [exp], timeout: 1)
    }

    func testEnvironmentDefaultsToFirebaseAndCanBeOverridden() {
        var env = EnvironmentValues()
        XCTAssertTrue(env.dataProvider is FirebaseManager, "default provider should be the live FirebaseManager")

        let mock = MockDataProvider()
        env.dataProvider = mock
        XCTAssertTrue(env.dataProvider === mock, "injected provider should override the default")
    }
}
