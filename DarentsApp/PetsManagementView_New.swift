//
//  PetsManagementView.swift
//  DarentsApp
//
//  Modern, Professional Design - Redesigned for premium UX
//

import SwiftUI
import PhotosUI

// MARK: - Main Pets View

struct PetsManagementView: View {
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var pets: [PetProfile] = []
    @State private var currentHousehold: Household?
    @State private var showingAddPet = false
    @State private var showingEditPet: PetProfile?
    @State private var petToDelete: PetProfile?
    @State private var alertMessage = ""
    @State private var showingAlert = false
    @State private var isLoading = false
    
    var body: some View {
        NavigationView {
            ZStack {
                // Subtle gradient background
                DarentsDesign.Colors.cream
                    .ignoresSafeArea()
                
                if isLoading {
                    VStack(spacing: 16) {
                        ProgressView()
                            .controlSize(.large)
                        Text("Loading your pack...")
                            .font(.qSubheadline)
                            .foregroundColor(.secondary)
                    }
                } else if pets.isEmpty {
                    // Premium empty state
                    ModernEmptyState(onAddDog: { showingAddPet = true })
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 20) {
                            // Household header (if available)
                            if let household = currentHousehold {
                                ModernHouseholdHeader(household: household)
                                    .padding(.horizontal)
                                    .padding(.top, 8)
                            }
                            
                            // Dogs section
                            VStack(alignment: .leading, spacing: 16) {
                                HStack {
                                    Text("My Dogs")
                                        .font(.qTitle2)
                                        .fontWeight(.bold)
                                    
                                    Spacer()
                                    
                                    Text("\(pets.count) \(pets.count == 1 ? "pup" : "pups")")
                                        .font(.qSubheadline)
                                        .foregroundColor(.secondary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color(.secondarySystemGroupedBackground))
                                        .cornerRadius(12)
                                }
                                .padding(.horizontal)
                                
                                ForEach(pets) { pet in
                                    ModernDogCard(
                                        pet: pet,
                                        onEdit: { showingEditPet = pet },
                                        onDelete: { petToDelete = pet }
                                    )
                                }
                            }
                        }
                        .padding(.vertical)
                    }
                }
            }
            .navigationTitle("Dogs")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if !pets.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            showingAddPet = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.body.weight(.semibold))
                                .foregroundColor(.accentColor)
                        }
                    }
                }
            }
            .sheet(isPresented: $showingAddPet) {
                if let household = currentHousehold {
                    ModernAddDogView(household: household, onComplete: loadPets)
                }
            }
            .sheet(item: $showingEditPet) { pet in
                if let household = currentHousehold {
                    ModernEditDogView(pet: pet, household: household, onComplete: loadPets)
                }
            }
            .alert("Delete \(petToDelete?.name ?? "Dog")?", isPresented: .constant(petToDelete != nil)) {
                Button("Cancel", role: .cancel) {
                    petToDelete = nil
                }
                Button("Delete", role: .destructive) {
                    if let pet = petToDelete {
                        deletePet(pet)
                    }
                }
            } message: {
                Text("This will permanently remove \(petToDelete?.name ?? "this dog") from your household. This action cannot be undone.")
            }
            .alert("Pets", isPresented: $showingAlert) {
                Button("OK") { }
            } message: {
                Text(alertMessage)
            }
            .onAppear(perform: loadPets)
        }
    }
    
    private func loadPets() {
        guard let userId = firebaseManager.currentUserId else { return }
        isLoading = true
        
        firebaseManager.fetchUserData(userId: userId) { userProfile, _, _ in
            guard let primaryHouseholdId = userProfile?.primaryHouseholdId else {
                DispatchQueue.main.async {
                    self.pets = []
                    self.isLoading = false
                }
                return
            }
            
            firebaseManager.fetchHousehold(householdId: primaryHouseholdId) { result in
                if case .success(let household) = result {
                    DispatchQueue.main.async {
                        self.currentHousehold = household
                    }
                }
            }
            
            firebaseManager.fetchHouseholdPets(householdId: primaryHouseholdId) { result in
                DispatchQueue.main.async {
                    self.pets = (try? result.get()) ?? []
                    self.isLoading = false
                }
            }
        }
    }
    
    private func deletePet(_ pet: PetProfile) {
        guard let petId = pet.id else { return }
        isLoading = true
        
        firebaseManager.deleteData(withId: petId, fromCollection: "pets") { error in
            DispatchQueue.main.async {
                self.isLoading = false
                self.petToDelete = nil
                
                if let error = error {
                    self.alertMessage = "Failed to delete: \(error.localizedDescription)"
                } else {
                    self.alertMessage = "\(pet.name) has been removed"
                    self.loadPets()
                }
                self.showingAlert = true
            }
        }
    }
}

// MARK: - Modern Household Header

struct ModernHouseholdHeader: View {
    let household: Household
    
    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(
                        colors: [DarentsDesign.Colors.brand.opacity(0.8), DarentsDesign.Colors.coral.opacity(0.8)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 56, height: 56)
                
                Image(systemName: "house.fill")
                    .font(.qTitle3)
                    .foregroundColor(.white)
            }
            
            VStack(alignment: .leading, spacing: 5) {
                Text(household.name)
                    .font(.qHeadline)
                    .fontWeight(.semibold)
                
                HStack(spacing: 14) {
                    Label("\(household.memberIds.count)", systemImage: "person.2")
                    HouseholdPetCountLabel(householdId: household.id, systemImage: "pawprint")
                }
                .font(.qCaption)
                .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(16)
    }
}

// MARK: - Modern Dog Card

struct ModernDogCard: View {
    let pet: PetProfile
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    var ageText: String {
        guard let birthdate = pet.birthdate else { return "Age unknown" }
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: birthdate, to: Date())
        
        if let years = components.year, years > 0 {
            return "\(years)y old"
        } else if let months = components.month, months > 0 {
            return "\(months)mo old"
        }
        return "Puppy"
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                // Modern avatar
                Group {
                    if let imageURL = pet.imageURL, !imageURL.isEmpty {
                        AsyncImage(url: URL(string: imageURL)) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                            case .empty:
                                ZStack {
                                    LinearGradient(
                                        colors: [DarentsDesign.Colors.brand.opacity(0.6), DarentsDesign.Colors.sage.opacity(0.6)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                    ProgressView()
                                        .tint(.white)
                                }
                            default:
                                ZStack {
                                    LinearGradient(
                                        colors: [DarentsDesign.Colors.brand.opacity(0.8), DarentsDesign.Colors.sage.opacity(0.8)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                    Text(String(pet.name.prefix(1)))
                                        .font(.quicksand(36, .bold))
                                        .foregroundColor(.white)
                                }
                            }
                        }
                    } else {
                        ZStack {
                            LinearGradient(
                                colors: [DarentsDesign.Colors.brand.opacity(0.8), DarentsDesign.Colors.sage.opacity(0.8)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            Text(String(pet.name.prefix(1)))
                                .font(.quicksand(36, .bold))
                                .foregroundColor(.white)
                        }
                    }
                }
                .frame(width: 80, height: 80)
                .cornerRadius(20)
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
                
                // Info
                VStack(alignment: .leading, spacing: 8) {
                    Text(pet.name)
                        .font(.qTitle3)
                        .fontWeight(.bold)
                    
                    if let breed = pet.breed, !breed.isEmpty {
                        Text(breed)
                            .font(.qSubheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    HStack(spacing: 12) {
                        Label(ageText, systemImage: "calendar")
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                        
                        if let weight = pet.weight {
                            Label("\(String(format: "%.0f", weight))lbs", systemImage: "scalemass")
                                .font(.qCaption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                Spacer()
                
                // Modern action menu
                Menu {
                    Button {
                        onEdit()
                    } label: {
                        Label("Edit Details", systemImage: "pencil")
                    }
                    
                    Divider()
                    
                    Button(role: .destructive) {
                        onDelete()
                    } label: {
                        Label("Remove Dog", systemImage: "trash")
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color(.tertiarySystemGroupedBackground))
                            .frame(width: 36, height: 36)
                        
                        Image(systemName: "ellipsis")
                            .font(.body.weight(.semibold))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding()
        }
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(20)
        .padding(.horizontal)
    }
}

// MARK: - Modern Empty State

struct ModernEmptyState: View {
    let onAddDog: () -> Void
    
    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            
            // Modern illustration
            ZStack {
                Circle()
                    .fill(LinearGradient(
                        colors: [DarentsDesign.Colors.brand.opacity(0.15), DarentsDesign.Colors.coral.opacity(0.15)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 160, height: 160)
                
                Image(systemName: "dog.fill")
                    .font(.quicksand(72))
                    .foregroundStyle(LinearGradient(
                        colors: [DarentsDesign.Colors.brand, DarentsDesign.Colors.coral],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
            }
            
            VStack(spacing: 12) {
                Text("No Dogs Yet")
                    .font(.qTitle)
                    .fontWeight(.bold)
                
                Text("Add your first furry friend to\nstart tracking their care")
                    .font(.qBody)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }
            
            Button(action: onAddDog) {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .font(.qBody)
                    Text("Add Your First Dog")
                        .fontWeight(.semibold)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(LinearGradient(
                    colors: [DarentsDesign.Colors.brand, DarentsDesign.Colors.coral],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
                .cornerRadius(16)
                .shadow(color: .orange.opacity(0.3), radius: 12, x: 0, y: 6)
            }
            .padding(.horizontal, 32)
            .padding(.top, 8)
            
            Spacer()
        }
    }
}

// MARK: - Modern Add/Edit Views
// (Keeping the existing AddDogView and EditDogView logic but with styling tweaks)

struct ModernAddDogView: View {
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
    @State private var alertMessage = ""
    @State private var showingAlert = false
    @State private var isLoading = false
    
    var body: some View {
        NavigationView {
            ZStack {
                Form {
                    Section {
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            HStack(spacing: 16) {
                                if let image = selectedImage {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 72, height: 72)
                                        .cornerRadius(16)
                                } else {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 16)
                                            .fill(Color(.tertiarySystemFill))
                                            .frame(width: 72, height: 72)
                                        
                                        Image(systemName: "camera.fill")
                                            .font(.qTitle3)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(selectedImage != nil ? "Change Photo" : "Add Photo")
                                        .font(.qSubheadline)
                                        .fontWeight(.medium)
                                    Text("Optional")
                                        .font(.qCaption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .onChange(of: selectedItem) { newItem in
                            Task { await loadImage(from: newItem) }
                        }
                    } header: {
                        Text("Photo")
                    }
                    
                    Section {
                        TextField("Name", text: $name)
                        TextField("Breed", text: $breed)
                    } header: {
                        Text("Basic Info")
                    }
                    
                    Section {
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
                    } header: {
                        Text("Details")
                    }
                }
                
                if isLoading {
                    Color.black.opacity(0.4)
                        .ignoresSafeArea()
                    
                    VStack(spacing: 16) {
                        ProgressView()
                            .controlSize(.large)
                            .tint(.white)
                        Text(selectedImage != nil ? "Uploading photo..." : "Saving...")
                            .foregroundColor(.white)
                            .font(.qSubheadline)
                            .fontWeight(.medium)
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
                    .fontWeight(.semibold)
                }
            }
            .alert("Add Dog", isPresented: $showingAlert) {
                Button("OK") {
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
        
        let pet = PetProfile(
            name: name,
            species: "Dog",
            breed: breed.isEmpty ? nil : breed,
            birthdate: hasBirthdate ? birthdate : nil,
            weight: weightValue,
            householdId: householdId
        )
        
        firebaseManager.addPetToHousehold(pet: pet, householdId: householdId) { error in
            if let error = error {
                DispatchQueue.main.async {
                    isLoading = false
                    alertMessage = "Failed: \(error.localizedDescription)"
                    showingAlert = true
                }
                return
            }
            
            if let image = selectedImage, let imageData = image.jpegData(compressionQuality: 0.7) {
                firebaseManager.fetchHouseholdPets(householdId: householdId) { result in
                    switch result {
                    case .success(let pets):
                        if let newPet = pets.first(where: { $0.name == name && $0.id != nil }),
                           let petId = newPet.id {
                            firebaseManager.uploadPetImage(imageData: imageData, petId: petId) { result in
                                switch result {
                                case .success(let imageURL):
                                    var updatedPet = newPet
                                    updatedPet.imageURL = imageURL
                                    firebaseManager.updatePet(pet: updatedPet) { _ in
                                        DispatchQueue.main.async {
                                            isLoading = false
                                            alertMessage = "🎉 \(name) added successfully!"
                                            showingAlert = true
                                        }
                                    }
                                case .failure:
                                    DispatchQueue.main.async {
                                        isLoading = false
                                        alertMessage = "🎉 \(name) added! (Photo upload failed)"
                                        showingAlert = true
                                    }
                                }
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
                DispatchQueue.main.async {
                    isLoading = false
                    alertMessage = "🎉 \(name) added successfully!"
                    showingAlert = true
                }
            }
        }
    }
}

struct ModernEditDogView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    let pet: PetProfile
    let household: Household
    let onComplete: () -> Void
    
    @State private var name = ""
    @State private var breed = ""
    @State private var birthdate = Date()
    @State private var hasBirthdate = false
    @State private var weight = ""
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var alertMessage = ""
    @State private var showingAlert = false
    @State private var isLoading = false
    
    var body: some View {
        NavigationView {
            ZStack {
                Form {
                    Section {
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            HStack(spacing: 16) {
                                if let image = selectedImage {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 72, height: 72)
                                        .cornerRadius(16)
                                } else if let imageURL = pet.imageURL, !imageURL.isEmpty {
                                    AsyncImage(url: URL(string: imageURL)) { phase in
                                        switch phase {
                                        case .success(let image):
                                            image
                                                .resizable()
                                                .scaledToFill()
                                                .frame(width: 72, height: 72)
                                                .cornerRadius(16)
                                        default:
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 16)
                                                    .fill(Color(.tertiarySystemFill))
                                                    .frame(width: 72, height: 72)
                                                
                                                Image(systemName: "camera.fill")
                                                    .font(.qTitle3)
                                                    .foregroundColor(.secondary)
                                            }
                                        }
                                    }
                                } else {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 16)
                                            .fill(Color(.tertiarySystemFill))
                                            .frame(width: 72, height: 72)
                                        
                                        Image(systemName: "camera.fill")
                                            .font(.qTitle3)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Change Photo")
                                        .font(.qSubheadline)
                                        .fontWeight(.medium)
                                    Text("Optional")
                                        .font(.qCaption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .onChange(of: selectedItem) { newItem in
                            Task { await loadImage(from: newItem) }
                        }
                    } header: {
                        Text("Photo")
                    }
                    
                    Section {
                        TextField("Name", text: $name)
                        TextField("Breed", text: $breed)
                    } header: {
                        Text("Basic Info")
                    }
                    
                    Section {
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
                    } header: {
                        Text("Details")
                    }
                }
                
                if isLoading {
                    Color.black.opacity(0.4)
                        .ignoresSafeArea()
                    
                    VStack(spacing: 16) {
                        ProgressView()
                            .controlSize(.large)
                            .tint(.white)
                        Text(selectedImage != nil ? "Uploading photo..." : "Saving changes...")
                            .foregroundColor(.white)
                            .font(.qSubheadline)
                            .fontWeight(.medium)
                    }
                }
            }
            .navigationTitle("Edit Dog")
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
                    .fontWeight(.semibold)
                }
            }
            .alert("Edit Dog", isPresented: $showingAlert) {
                Button("OK") {
                    if alertMessage.contains("success") {
                        onComplete()
                        dismiss()
                    }
                }
            } message: {
                Text(alertMessage)
            }
            .onAppear {
                name = pet.name
                breed = pet.breed ?? ""
                if let petBirthdate = pet.birthdate {
                    birthdate = petBirthdate
                    hasBirthdate = true
                }
                if let petWeight = pet.weight {
                    weight = String(format: "%.0f", petWeight)
                }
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
        if let image = selectedImage, let imageData = image.jpegData(compressionQuality: 0.7) {
            firebaseManager.uploadPetImage(imageData: imageData, petId: petId) { result in
                switch result {
                case .success(let imageURL):
                    updatedPet.imageURL = imageURL
                    savePetChanges(updatedPet)
                case .failure(let error):
                    DispatchQueue.main.async {
                        isLoading = false
                        alertMessage = "Failed to upload photo: \(error.localizedDescription)"
                        showingAlert = true
                    }
                }
            }
        } else {
            savePetChanges(updatedPet)
        }
    }
    
    private func savePetChanges(_ updatedPet: PetProfile) {
        firebaseManager.updatePet(pet: updatedPet) { error in
            DispatchQueue.main.async {
                isLoading = false
                if let error = error {
                    alertMessage = "Failed to update: \(error.localizedDescription)"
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
