//
//  PetsManagementView.swift
//  DarentsApp
//
//  Created by Tia Burton on 1/10/26.
//

import SwiftUI
import PhotosUI

// MARK: - Pets Management View (Household-Based)

//struct PetsManagementView: View {
//    @StateObject private var firebaseManager = FirebaseManager.shared
//    @State private var pets: [PetProfile] = []
//    @State private var currentHousehold: Household?
//    @State private var showingAddPet = false
//    @State private var showingEditPet: PetProfile?
//    @State private var showingDeleteAlert = false
//    @State private var petToDelete: PetProfile?
//    @State private var alertMessage = ""
//    @State private var showingAlert = false
//    @State private var isLoading = false
//    
//    var body: some View {
//        NavigationView {
//            ZStack {
//                // Background gradient
//                LinearGradient(
//                    colors: [Color(.systemBackground), Color(.systemGray6)],
//                    startPoint: .top,
//                    endPoint: .bottom
//                )
//                .ignoresSafeArea()
//                
//                if isLoading {
//                    ProgressView("Loading dogs...")
//                        .scaleEffect(1.2)
//                } else {
//                    ScrollView {
//                        VStack(spacing: 20) {
//                            if pets.isEmpty {
//                                EmptyDogsView(onAddDog: { showingAddPet = true })
//                            } else {
//                                // Household Info Card
//                                if let household = currentHousehold {
//                                    HouseholdInfoCard(household: household)
//                                        .padding(.horizontal)
//                                        .padding(.top)
//                                }
//                                
//                                // Dogs Grid
//                                LazyVStack(spacing: 16) {
//                                    ForEach(pets) { pet in
//                                        DogCard(
//                                            pet: pet,
//                                            onEdit: {
//                                                showingEditPet = pet
//                                            },
//                                            onDelete: {
//                                                petToDelete = pet
//                                                showingDeleteAlert = true
//                                            }
//                                        )
//                                    }
//                                }
//                                .padding(.horizontal)
//                            }
//                        }
//                        .padding(.vertical)
//                    }
//                }
//            }
//            .navigationTitle("My Dogs")
//            .navigationBarTitleDisplayMode(.large)
//            .toolbar {
//                ToolbarItem(placement: .navigationBarTrailing) {
//                    Button {
//                        showingAddPet = true
//                    } label: {
//                        Image(systemName: "plus.circle.fill")
//                            .font(.title2)
//                            .symbolRenderingMode(.hierarchical)
//                            .foregroundColor(.accentColor)
//                    }
//                }
//            }
//            .sheet(isPresented: $showingAddPet) {
//                if let household = currentHousehold {
//                    AddDogView(household: household) {
//                        loadPets()
//                    }
//                }
//            }
//            .sheet(item: $showingEditPet) { pet in
//                if let household = currentHousehold {
//                    EditDogView(pet: pet, household: household) {
//                        loadPets()
//                    }
//                }
//            }
//            .alert("Delete Dog", isPresented: $showingDeleteAlert) {
//                Button("Cancel", role: .cancel) { }
//                Button("Delete", role: .destructive) {
//                    if let pet = petToDelete {
//                        deletePet(pet)
//                    }
//                }
//            } message: {
//                Text("Are you sure you want to delete \(petToDelete?.name ?? "this dog")? This action cannot be undone.")
//            }
//            .alert("Dogs", isPresented: $showingAlert) {
//                Button("OK", role: .cancel) { }
//            } message: {
//                Text(alertMessage)
//            }
//            .onAppear {
//                loadPets()
//            }
//        }
//    }
//    
//    // MARK: - Data Loading
//    
//    private func loadPets() {
//        guard let userId = firebaseManager.currentUserId else { return }
//        
//        isLoading = true
//        
//        // Get user's primary household
//        firebaseManager.fetchUserData(userId: userId) { userProfile, _, error in
//            if let error = error {
//                print("Error loading user profile: \(error.localizedDescription)")
//                DispatchQueue.main.async {
//                    self.isLoading = false
//                }
//                return
//            }
//            
//            guard let primaryHouseholdId = userProfile?.primaryHouseholdId else {
//                print("No primary household set")
//                DispatchQueue.main.async {
//                    self.pets = []
//                    self.isLoading = false
//                }
//                return
//            }
//            
//            // Load household details
//            firebaseManager.fetchHousehold(householdId: primaryHouseholdId) { result in
//                if case .success(let household) = result {
//                    DispatchQueue.main.async {
//                        self.currentHousehold = household
//                    }
//                }
//            }
//            
//            // Load pets from the household
//            firebaseManager.fetchHouseholdPets(householdId: primaryHouseholdId) { result in
//                DispatchQueue.main.async {
//                    switch result {
//                    case .success(let petProfiles):
//                        self.pets = petProfiles
//                    case .failure(let error):
//                        print("Error loading household pets: \(error.localizedDescription)")
//                        self.pets = []
//                    }
//                    self.isLoading = false
//                }
//            }
//        }
//    }
//    
//    // MARK: - Actions
//    
//    private func deletePet(_ pet: PetProfile) {
//        guard let petId = pet.id else { return }
//        
//        isLoading = true
//        
//        firebaseManager.deleteData(withId: petId, fromCollection: "pets") { error in
//            DispatchQueue.main.async {
//                self.isLoading = false
//                
//                if let error = error {
//                    alertMessage = "Failed to delete dog: \(error.localizedDescription)"
//                } else {
//                    alertMessage = "\(pet.name) has been deleted"
//                    loadPets()
//                }
//                showingAlert = true
//            }
//        }
//    }
//}

// MARK: - Household Info Card

struct HouseholdInfoCard: View {
    let household: Household
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "house.fill")
                .font(.title2)
                .foregroundStyle(
                    LinearGradient(
                        colors: [.orange, .pink],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 50, height: 50)
                .background(Color.orange.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            
            VStack(alignment: .leading, spacing: 4) {
                Text(household.name)
                    .font(.headline)
                
                HStack(spacing: 12) {
                    Label("\(household.memberIds.count)", systemImage: "person.2.fill")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Label("\(household.petIds?.count ?? 0)", systemImage: "pawprint.fill")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        )
    }
}

// MARK: - Dog Card

struct DogCard: View {
    let pet: PetProfile
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    var ageText: String {
        guard let birthdate = pet.birthdate else { return "" }
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: birthdate, to: Date())
        
        if let years = components.year, years > 0 {
            return "\(years) year\(years == 1 ? "" : "s") old"
        } else if let months = components.month, months > 0 {
            return "\(months) month\(months == 1 ? "" : "s") old"
        }
        return "Puppy"
    }
    
    var body: some View {
        HStack(spacing: 16) {
            // Dog Avatar/Photo
            Group {
                if let imageURL = pet.imageURL, !imageURL.isEmpty {
                    AsyncImage(url: URL(string: imageURL)) { phase in
                        switch phase {
                        case .empty:
                            Circle()
                                .fill(Color.gray.opacity(0.3))
                                .frame(width: 70, height: 70)
                                .overlay(ProgressView())
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                                .frame(width: 70, height: 70)
                                .clipShape(Circle())
                                .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
                        case .failure:
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [.blue, .purple],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 70, height: 70)
                                .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
                                .overlay(
                                    Text(String(pet.name.prefix(1)))
                                        .font(.system(size: 32, weight: .bold))
                                        .foregroundColor(.white)
                                )
                        @unknown default:
                            Circle()
                                .fill(Color.gray.opacity(0.3))
                                .frame(width: 70, height: 70)
                        }
                    }
                } else {
                    // Default avatar with initial
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [.blue, .purple],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 70, height: 70)
                            .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
                        
                        Text(String(pet.name.prefix(1)))
                            .font(.system(size: 32, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
            }
            
            // Dog Info
            VStack(alignment: .leading, spacing: 6) {
                Text(pet.name)
                    .font(.title3)
                    .fontWeight(.bold)
                
                if let breed = pet.breed, !breed.isEmpty {
                    Text(breed)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                if !ageText.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.caption)
                        Text(ageText)
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                
                if let weight = pet.weight {
                    HStack(spacing: 4) {
                        Image(systemName: "scalemass")
                            .font(.caption)
                        Text("\(String(format: "%.1f", weight)) lbs")
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Action Menu
            Menu {
                Button {
                    onEdit()
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle.fill")
                    .font(.title3)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 4)
        )
    }
}

// MARK: - Empty Dogs View

struct EmptyDogsView: View {
    let onAddDog: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            
            // Dog Illustration
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.orange.opacity(0.2), .pink.opacity(0.2)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 140, height: 140)
                
                Image(systemName: "dog.fill")
                    .font(.system(size: 70))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.orange, .pink],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            
            VStack(spacing: 12) {
                Text("No Dogs Yet")
                    .font(.title)
                    .fontWeight(.bold)
                
                Text("Add your first furry friend to start\ntracking their care and activities")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            Button(action: onAddDog) {
                Label("Add Your First Dog", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(
                        LinearGradient(
                            colors: [.orange, .pink],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(16)
                    .shadow(color: .orange.opacity(0.3), radius: 12, x: 0, y: 6)
            }
            .padding(.horizontal, 40)
            
            Spacer()
        }
        .padding()
    }
}

// MARK: - Add Dog View

struct AddDogView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    let household: Household
    let onComplete: () -> Void
    
    @State private var name = ""
    @State private var breed = ""
    @State private var birthdate = Date()
    @State private var hasBirthdate = false
    @State private var weight = ""
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var isLoading = false
    
    var body: some View {
        NavigationView {
            ZStack {
                Form {
                    Section("Photo") {
                        PhotosPicker(selection: $selectedItem, matching: .images, photoLibrary: .shared()) {
                            HStack {
                                if let image = selectedImage {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 80, height: 80)
                                        .clipShape(Circle())
                                        .overlay(
                                            Circle()
                                                .stroke(Color.accentColor, lineWidth: 2)
                                        )
                                } else {
                                    ZStack {
                                        Circle()
                                            .fill(Color(.systemGray5))
                                            .frame(width: 80, height: 80)
                                        
                                        Image(systemName: "camera.fill")
                                            .font(.title2)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(selectedImage != nil ? "Change Photo" : "Add Photo")
                                        .font(.headline)
                                    Text("Tap to select from library")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .onChange(of: selectedItem) { newItem in
                            Task { await loadImage(from: newItem) }
                        }
                    }
                    
                    Section("Dog Information") {
                        TextField("Name", text: $name)
                            .textInputAutocapitalization(.words)
                        
                        TextField("Breed", text: $breed)
                            .textInputAutocapitalization(.words)
                    }
                    
                    Section("Details") {
                        Toggle("I know the birthdate", isOn: $hasBirthdate)
                        
                        if hasBirthdate {
                            DatePicker("Birthdate", selection: $birthdate, displayedComponents: .date)
                        }
                        
                        HStack {
                            TextField("Weight", text: $weight)
                                .keyboardType(.decimalPad)
                            Text("lbs")
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    Section {
                        Text("🐕 This dog will be added to \(household.name) and visible to all household members.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                if isLoading {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                    
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.5)
                            .tint(.white)
                        
                        Text(selectedImage != nil ? "Uploading photo..." : "Saving...")
                            .foregroundColor(.white)
                            .font(.headline)
                    }
                }
            }
            .navigationTitle("Add Dog")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        saveDog()
                    }
                    .disabled(name.isEmpty || isLoading)
                }
            }
            .alert("Add Dog", isPresented: $showingAlert) {
                Button("OK", role: .cancel) {
                    if alertMessage.contains("success") {
                        onComplete()
                        dismiss()
                    }
                }
            } message: {
                Text(alertMessage)
            }
        }
    }
    
    private func loadImage(from item: PhotosPickerItem?) async {
        guard let item = item else { return }
        if let data = try? await item.loadTransferable(type: Data.self),
           let uiImage = UIImage(data: data) {
            await MainActor.run {
                self.selectedImage = uiImage
            }
        }
    }
    
    private func saveDog() {
        guard let householdId = household.id else { return }
        
        isLoading = true
        
        let weightValue = Double(weight.trimmingCharacters(in: .whitespaces))
        
        var pet = PetProfile(
            name: name,
            species: "Dog",
            breed: breed.isEmpty ? nil : breed,
            birthdate: hasBirthdate ? birthdate : nil,
            weight: weightValue,
            householdId: householdId
        )
        
        // First, add the pet to get an ID
        firebaseManager.addPetToHousehold(pet: pet, householdId: householdId) { error in
            if let error = error {
                DispatchQueue.main.async {
                    isLoading = false
                    alertMessage = "Failed to add dog: \(error.localizedDescription)"
                    showingAlert = true
                }
                return
            }
            
            // If there's an image, upload it
            if let image = selectedImage,
               let imageData = image.jpegData(compressionQuality: 0.7) {
                
                // Get the pet ID from the newly created pet
                firebaseManager.fetchHouseholdPets(householdId: householdId) { result in
                    switch result {
                    case .success(let pets):
                        // Find the pet we just created by name
                        if let newPet = pets.first(where: { $0.name == name && $0.id != nil }),
                           let petId = newPet.id {
                            
                            // Upload the image
                            firebaseManager.uploadPetImage(imageData: imageData, petId: petId) { result in
                                switch result {
                                case .success(let imageURL):
                                    // Update the pet with the image URL
                                    var updatedPet = newPet
                                    updatedPet.imageURL = imageURL
                                    
                                    firebaseManager.updatePet(pet: updatedPet) { error in
                                        DispatchQueue.main.async {
                                            isLoading = false
                                            if let error = error {
                                                alertMessage = "Dog added, but failed to save photo: \(error.localizedDescription)"
                                            } else {
                                                alertMessage = "🎉 \(name) added successfully with photo!"
                                            }
                                            showingAlert = true
                                        }
                                    }
                                    
                                case .failure(let error):
                                    DispatchQueue.main.async {
                                        isLoading = false
                                        alertMessage = "Dog added, but failed to upload photo: \(error.localizedDescription)"
                                        showingAlert = true
                                    }
                                }
                            }
                        } else {
                            DispatchQueue.main.async {
                                isLoading = false
                                alertMessage = "🎉 \(name) added successfully!"
                                showingAlert = true
                            }
                        }
                        
                    case .failure:
                        DispatchQueue.main.async {
                            isLoading = false
                            alertMessage = "🎉 \(name) added successfully!"
                            showingAlert = true
                        }
                    }
                }
            } else {
                // No image to upload
                DispatchQueue.main.async {
                    isLoading = false
                    alertMessage = "🎉 \(name) added successfully!"
                    showingAlert = true
                }
            }
        }
    }
}

// MARK: - Edit Dog View

struct EditDogView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    let pet: PetProfile
    let household: Household
    let onComplete: () -> Void
    
    @State private var name: String
    @State private var breed: String
    @State private var birthdate: Date
    @State private var hasBirthdate: Bool
    @State private var weight: String
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var currentImageURL: String?
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var isLoading = false
    
    init(pet: PetProfile, household: Household, onComplete: @escaping () -> Void) {
        self.pet = pet
        self.household = household
        self.onComplete = onComplete
        
        _name = State(initialValue: pet.name)
        _breed = State(initialValue: pet.breed ?? "")
        _birthdate = State(initialValue: pet.birthdate ?? Date())
        _hasBirthdate = State(initialValue: pet.birthdate != nil)
        _weight = State(initialValue: pet.weight != nil ? String(format: "%.1f", pet.weight!) : "")
        _currentImageURL = State(initialValue: pet.imageURL)
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                Form {
                    Section("Photo") {
                        PhotosPicker(selection: $selectedItem, matching: .images, photoLibrary: .shared()) {
                            HStack {
                                // Show selected image, or current image, or placeholder
                                if let image = selectedImage {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 80, height: 80)
                                        .clipShape(Circle())
                                        .overlay(
                                            Circle()
                                                .stroke(Color.accentColor, lineWidth: 2)
                                        )
                                } else if let imageURL = currentImageURL, !imageURL.isEmpty {
                                    AsyncImage(url: URL(string: imageURL)) { phase in
                                        switch phase {
                                        case .success(let image):
                                            image
                                                .resizable()
                                                .scaledToFill()
                                                .frame(width: 80, height: 80)
                                                .clipShape(Circle())
                                                .overlay(
                                                    Circle()
                                                        .stroke(Color.accentColor, lineWidth: 2)
                                                )
                                        default:
                                            ZStack {
                                                Circle()
                                                    .fill(Color(.systemGray5))
                                                    .frame(width: 80, height: 80)
                                                
                                                Image(systemName: "camera.fill")
                                                    .font(.title2)
                                                    .foregroundColor(.secondary)
                                            }
                                        }
                                    }
                                } else {
                                    ZStack {
                                        Circle()
                                            .fill(Color(.systemGray5))
                                            .frame(width: 80, height: 80)
                                        
                                        Image(systemName: "camera.fill")
                                            .font(.title2)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(selectedImage != nil || currentImageURL != nil ? "Change Photo" : "Add Photo")
                                        .font(.headline)
                                    Text("Tap to select from library")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .onChange(of: selectedItem) { newItem in
                            Task { await loadImage(from: newItem) }
                        }
                    }
                    
                    Section("Dog Information") {
                        TextField("Name", text: $name)
                            .textInputAutocapitalization(.words)
                        
                        TextField("Breed", text: $breed)
                            .textInputAutocapitalization(.words)
                    }
                    
                    Section("Details") {
                        Toggle("I know the birthdate", isOn: $hasBirthdate)
                        
                        if hasBirthdate {
                            DatePicker("Birthdate", selection: $birthdate, displayedComponents: .date)
                        }
                        
                        HStack {
                            TextField("Weight", text: $weight)
                                .keyboardType(.decimalPad)
                            Text("lbs")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                if isLoading {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                    
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.5)
                            .tint(.white)
                        
                        Text(selectedImage != nil ? "Uploading photo..." : "Saving...")
                            .foregroundColor(.white)
                            .font(.headline)
                    }
                }
            }
            .navigationTitle("Edit \(pet.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        updateDog()
                    }
                    .disabled(name.isEmpty || isLoading)
                }
            }
            .alert("Edit Dog", isPresented: $showingAlert) {
                Button("OK", role: .cancel) {
                    if alertMessage.contains("success") {
                        onComplete()
                        dismiss()
                    }
                }
            } message: {
                Text(alertMessage)
            }
        }
    }
    
    private func loadImage(from item: PhotosPickerItem?) async {
        guard let item = item else { return }
        if let data = try? await item.loadTransferable(type: Data.self),
           let uiImage = UIImage(data: data) {
            await MainActor.run {
                self.selectedImage = uiImage
            }
        }
    }
    
    private func updateDog() {
        guard let petId = pet.id else { return }
        
        isLoading = true
        
        let weightValue = Double(weight.trimmingCharacters(in: .whitespaces))
        
        var updatedPet = pet
        updatedPet.name = name
        updatedPet.breed = breed.isEmpty ? nil : breed
        updatedPet.birthdate = hasBirthdate ? birthdate : nil
        updatedPet.weight = weightValue
        
        // If there's a new image, upload it first
        if let image = selectedImage,
           let imageData = image.jpegData(compressionQuality: 0.7) {
            
            firebaseManager.uploadPetImage(imageData: imageData, petId: petId) { result in
                switch result {
                case .success(let imageURL):
                    // Update pet with new image URL
                    updatedPet.imageURL = imageURL
                    self.savePetProfile(updatedPet)
                    
                case .failure(let error):
                    DispatchQueue.main.async {
                        isLoading = false
                        alertMessage = "Failed to upload photo: \(error.localizedDescription)"
                        showingAlert = true
                    }
                }
            }
        } else {
            // No new image, just save the pet
            savePetProfile(updatedPet)
        }
    }
    
    private func savePetProfile(_ pet: PetProfile) {
        firebaseManager.updatePet(pet: pet) { error in
            DispatchQueue.main.async {
                isLoading = false
                
                if let error = error {
                    alertMessage = "Failed to update dog: \(error.localizedDescription)"
                } else {
                    alertMessage = "✅ \(name) updated successfully!"
                }
                showingAlert = true
            }
        }
    }
}

// MARK: - Preview

#Preview {
    PetsManagementView()
}
