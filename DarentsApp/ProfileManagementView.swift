//
//  ProfileManagementView.swift
//  DarentsApp
//
//  Created by Tia Burton on 1/10/26.
//

import SwiftUI
import PhotosUI

// Note: This file depends on DesignSystem.swift for DarentsDesign components

// MARK: - Local DesignSystem Fallbacks (compile-time shims)
// These provide local defaults if your DesignSystem doesn't define them yet.
// Remove these when the real implementations exist in DesignSystem.swift.
fileprivate extension DarentsDesign.Colors {
    static var secondaryText: Color { Color.secondary }
    static var accentBlue: Color { accent }
}

fileprivate extension View {
    func darentsCardStyle() -> some View {
        self
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: DarentsDesign.CornerRadius.lg)
                    .fill(DarentsDesign.Colors.secondaryBackground)
                    .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 4)
            )
    }
}

// MARK: - Supporting Components

private struct ProfileButton: View {
    let title: String
    let icon: String
    let gradient: LinearGradient
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.qHeadline)
                Text(title)
                    .font(.body.weight(.semibold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(gradient)
            .cornerRadius(16)
            .shadow(color: Color.black.opacity(0.2), radius: 12, x: 0, y: 6)
        }
    }
}

// Note: ToastView is now handled by the DesignSystem's darentsToast modifier

// MARK: - Enhanced Profile View (Refined UI/UX, aligned with DesignSystem)

struct ProfileManagementView: View {
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var userProfile: UserProfile?
    @State private var humanProfile: HumanProfile?
    @State private var households: [Household] = []
    @State private var isLoading = true
    @State private var showingEditProfile = false
    @State private var showingCreateHousehold = false
    @State private var showingJoinHousehold = false
    @State private var selectedHousehold: Household?
    @State private var alertMessage = ""
    @State private var showingAlert = false
    @State private var toast: DarentsToast? = nil

    var body: some View {
        NavigationView {
            ZStack {
                DarentsDesign.Colors.cream
                    .ignoresSafeArea()
                
                if isLoading {
                    ProgressView()
                        .scaleEffect(1.2)
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 48) {
                            ProfileHeroHeader(
                                userProfile: userProfile,
                                humanProfile: humanProfile,
                                onEdit: { showingEditProfile = true },
                                onInvite: handleInvite
                            )
                            .padding(.horizontal, 32)
                            .padding(.top, 24)

                            // Households
                            VStack(alignment: .leading, spacing: 24) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text("Households")
                                        .font(.title2.bold())
                                        .foregroundColor(.primary)

                                    Spacer()

                                    Menu {
                                        Button {
                                            showingCreateHousehold = true
                                        } label: {
                                            Label("Create Household", systemImage: "house.fill")
                                        }

                                        Button {
                                            showingJoinHousehold = true
                                        } label: {
                                            Label("Join Household", systemImage: "person.badge.plus")
                                        }
                                    } label: {
                                        Label("Add", systemImage: "plus.circle.fill")
                                            .font(.title3.weight(.semibold))
                                            .foregroundColor(DarentsDesign.Colors.accent)
                                    }
                                }
                                .padding(.horizontal, 32)

                                if households.isEmpty {
                                    RefinedEmptyHouseholdsView(
                                        onCreate: { showingCreateHousehold = true },
                                        onJoin: { showingJoinHousehold = true }
                                    )
                                    .padding(.horizontal, 32)
                                } else {
                                    VStack(spacing: 16) {
                                        ForEach(households) { household in
                                            RefinedHouseholdCard(
                                                household: household,
                                                isPrimary: household.id == userProfile?.primaryHouseholdId
                                            )
                                            .onTapGesture { selectedHousehold = household }
                                            .contextMenu {
                                                if let householdId = household.id {
                                                    if householdId != userProfile?.primaryHouseholdId {
                                                        Button {
                                                            setPrimaryHousehold(householdId: householdId)
                                                        } label: {
                                                            Label("Set as Primary", systemImage: "star.fill")
                                                        }
                                                    } else {
                                                        Label("Primary Household", systemImage: "star.fill")
                                                    }
                                                    Button {
                                                        UIPasteboard.general.string = household.inviteCode
                                                    } label: {
                                                        Label("Copy Invite Code", systemImage: "doc.on.doc")
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 32)
                                }
                            }

                            // Account Actions
                            VStack(spacing: 20) {
                                DarentsButton(
                                    "Sign Out",
                                    icon: "rectangle.portrait.and.arrow.right",
                                    style: .secondary
                                ) {
                                    firebaseManager.signOut()
                                }

                                // Quiet, text-only destructive action (loud only after confirmation)
                                Button(action: showDeleteAccountConfirmation) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "trash")
                                        Text("Delete Account")
                                    }
                                    .font(DarentsDesign.Typography.footnote)
                                    .foregroundColor(DarentsDesign.Colors.destructive)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                }
                            }
                            .padding(.horizontal, 32)
                            .padding(.bottom, 32)
                        }
                    }
                }
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showingEditProfile) {
                EditProfileView(
                    userProfile: userProfile,
                    humanProfile: humanProfile,
                    onSave: { updatedProfile in
                        saveHumanProfile(updatedProfile)
                    }
                )
            }
            .sheet(isPresented: $showingCreateHousehold) {
                CreateHouseholdView { householdName in
                    createHousehold(name: householdName)
                }
            }
            .sheet(isPresented: $showingJoinHousehold) {
                JoinHouseholdView { inviteCode in
                    joinHousehold(inviteCode: inviteCode)
                }
            }
            .sheet(item: $selectedHousehold) { household in
                HouseholdDetailView(household: household) {
                    loadData()
                }
            }
            .alert("Profile", isPresented: $showingAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(alertMessage)
            }
            .onAppear {
                firebaseManager.forceAuthStateRefresh()
                loadData()
            }
            .darentsToast(toast: $toast)
        }
    }

    // MARK: - Data Loading

    private func loadData() {
        guard let userId = firebaseManager.currentUserId else { return }

        isLoading = true

        firebaseManager.fetchUserData(userId: userId) { profile, _, _ in
            if let profile = profile {
                self.userProfile = profile
            }

            firebaseManager.fetchUserHouseholds { result in
                switch result {
                case .success(let households):
                    self.households = households

                    if let primaryHouseholdId = profile?.primaryHouseholdId {
                        loadHumanProfile(householdId: primaryHouseholdId, userId: userId)
                    }

                case .failure(let error):
                    print("Error loading households: \(error.localizedDescription)")
                }

                DispatchQueue.main.async {
                    isLoading = false
                }
            }
        }
    }

    private func loadHumanProfile(householdId: String, userId: String) {
        firebaseManager.fetchHouseholdMembers(householdId: householdId) { result in
            switch result {
            case .success(let members):
                DispatchQueue.main.async {
                    self.humanProfile = members.first(where: { $0.userId == userId })
                }
            case .failure(let error):
                print("Error loading human profile: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Actions

    private func setPrimaryHousehold(householdId: String) {
        isLoading = true
        firebaseManager.setPrimaryHousehold(householdId: householdId) { error in
            DispatchQueue.main.async {
                self.isLoading = false
                if let error = error {
                    self.alertMessage = "Failed to set primary household: \(error.localizedDescription)"
                } else {
                    self.alertMessage = "Primary household updated"
                    self.userProfile?.primaryHouseholdId = householdId
                    self.loadData()
                }
                self.showingAlert = true
            }
        }
    }

    private func handleInvite() {
        guard let primaryId = userProfile?.primaryHouseholdId,
              let primary = households.first(where: { $0.id == primaryId }) else {
            toast = DarentsToast(title: "No primary household", subtitle: "Create or join one to invite", icon: "exclamationmark.triangle.fill", style: .warning, duration: 2.2)
            return
        }
        UIPasteboard.general.string = primary.inviteCode
        toast = DarentsToast(title: "Invite code copied", subtitle: primary.inviteCode, icon: "doc.on.doc.fill", style: .success, duration: 1.8)
    }

    private func showDeleteAccountConfirmation() {
        let alert = UIAlertController(
            title: "Delete Account",
            message: "This will permanently delete your account and all associated data including:\n\n• Your profile\n• All households you created (if you're the only member)\n• Your membership in all households\n• All your activities\n• All your posts\n\nThis action cannot be undone. Are you absolutely sure?",
            preferredStyle: .alert
        )

        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete My Account", style: .destructive) { _ in
            self.deleteAccount()
        })

        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootViewController = windowScene.windows.first?.rootViewController {
            rootViewController.present(alert, animated: true)
        }
    }

    private func deleteAccount() {
        isLoading = true

        firebaseManager.deleteUserAccount { error in
            DispatchQueue.main.async {
                self.isLoading = false

                if let error = error {
                    let errorString = error.localizedDescription.lowercased()

                    if errorString.contains("permission") ||
                       errorString.contains("insufficient") ||
                       errorString.contains("missing") {
                        print("⚠️ Zombie state detected - forcing sign out")
                        self.firebaseManager.signOut()
                    } else {
                        self.alertMessage = "Failed to delete account: \(error.localizedDescription)\n\nYou may need to sign in again to complete this action."
                        self.showingAlert = true
                    }
                } else {
                    print("✅ Account deleted successfully - auth listener will redirect to login")
                }
            }
        }
    }

    private func saveHumanProfile(_ profile: HumanProfile) {
        guard let primaryHouseholdId = userProfile?.primaryHouseholdId else {
            alertMessage = "Please create or join a household first"
            showingAlert = true
            return
        }

        firebaseManager.saveHumanProfile(profile: profile, householdId: primaryHouseholdId) { error in
            DispatchQueue.main.async {
                if let error = error {
                    alertMessage = "Failed to save profile: \(error.localizedDescription)"
                } else {
                    alertMessage = "Profile updated successfully"
                    loadData()
                }
                showingAlert = true
            }
        }
    }

    private func createHousehold(name: String) {
        firebaseManager.createHousehold(name: name) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let household):
                    guard let householdId = household.id,
                          let userId = self.firebaseManager.currentUserId else {
                        self.alertMessage = "Household '\(household.name)' created!\nInvite Code: \(household.inviteCode)\n\nBut could not create profile"
                        self.showingAlert = true
                        self.loadData()
                        return
                    }

                    let displayName = self.userProfile?.displayName ??
                    self.userProfile?.email.components(separatedBy: "@").first ??
                                    "Owner"

                    let humanProfile = HumanProfile(
                        name: displayName,
                        role: "Owner",
                        householdId: householdId,
                        userId: userId
                    )

                    self.firebaseManager.saveHumanProfile(profile: humanProfile, householdId: householdId) { error in
                        DispatchQueue.main.async {
                            if let error = error {
                                self.alertMessage = "Household '\(household.name)' created!\nInvite Code: \(household.inviteCode)\n\nBut failed to create profile: \(error.localizedDescription)"
                            } else {
                                self.alertMessage = "Household '\(household.name)' created!\nInvite Code: \(household.inviteCode)"
                            }
                            self.showingAlert = true
                            self.loadData()
                        }
                    }

                case .failure(let error):
                    self.alertMessage = "Failed to create household: \(error.localizedDescription)"
                    self.showingAlert = true
                }
            }
        }
    }

    private func joinHousehold(inviteCode: String) {
        firebaseManager.joinHousehold(inviteCode: inviteCode) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let household):
                    guard let householdId = household.id,
                          let userId = self.firebaseManager.currentUserId else {
                        self.alertMessage = "Joined '\(household.name)' but could not create profile"
                        self.showingAlert = true
                        self.loadData()
                        return
                    }

                    let displayName = self.userProfile?.displayName ??
                    self.userProfile?.email.components(separatedBy: "@").first ??
                                    "New Member"

                    let humanProfile = HumanProfile(
                        name: displayName,
                        role: "Pet Parent",
                        householdId: householdId,
                        userId: userId
                    )

                    self.firebaseManager.saveHumanProfile(profile: humanProfile, householdId: householdId) { error in
                        DispatchQueue.main.async {
                            if let error = error {
                                self.alertMessage = "Joined '\(household.name)' but failed to create profile: \(error.localizedDescription)"
                            } else {
                                self.alertMessage = "Successfully joined '\(household.name)'! You can now edit your profile."
                            }
                            self.showingAlert = true
                            self.loadData()
                        }
                    }

                case .failure(let error):
                    self.alertMessage = "Failed to join household: \(error.localizedDescription)"
                    self.showingAlert = true
                }
            }
        }
    }
}

// MARK: - Profile Hero Header

private struct ProfileHeroHeader: View {
    let userProfile: UserProfile?
    let humanProfile: HumanProfile?
    let onEdit: () -> Void
    let onInvite: () -> Void

    var displayName: String {
        humanProfile?.name ?? userProfile?.displayName ?? "User"
    }

    var role: String {
        humanProfile?.role ?? "Pet Parent"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(DarentsDesign.Colors.brand)
                        .frame(width: 84, height: 84)
                        .shadow(color: DarentsDesign.Colors.brand.opacity(0.3), radius: 10, x: 0, y: 4)
                    Text(String(displayName.prefix(1)).uppercased())
                        .font(.quicksand(34, .bold))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(displayName)
                        .font(DarentsDesign.Typography.title2)
                        .foregroundColor(DarentsDesign.Colors.brand)

                    HStack(spacing: 8) {
                        Image(systemName: "pawprint.fill")
                            .foregroundColor(DarentsDesign.Colors.accent)
                            .font(.quicksand(12, .semibold))
                        Text(role)
                            .font(DarentsDesign.Typography.subheadline)
                            .foregroundColor(DarentsDesign.Colors.secondaryText)
                    }

                    if let email = userProfile?.email {
                        Text(email)
                            .font(DarentsDesign.Typography.footnote)
                            .foregroundColor(DarentsDesign.Colors.secondaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }

                Spacer()
            }

            HStack(spacing: 12) {
                DarentsButton("Edit Profile", icon: "pencil", action: onEdit)
                DarentsButton("Invite", icon: "paperplane.fill", style: .outline, action: onInvite)
            }
        }
        .darentsCardStyle()
    }
}

// MARK: - Household Card (Refined)

private struct RefinedHouseholdCard: View {
    let household: Household
    let isPrimary: Bool

    private var gradient: LinearGradient {
        isPrimary ? DarentsDesign.Gradients.brand : DarentsDesign.Gradients.subtle
    }
    
    var body: some View {
        HStack(spacing: 24) {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(gradient)
                    .frame(width: 56, height: 56)
                Image(systemName: isPrimary ? "house.fill" : "house")
                    .foregroundColor(.white)
                    .font(.qTitle3)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    Text(household.name)
                        .font(DarentsDesign.Typography.headline)
                        .foregroundColor(DarentsDesign.Colors.accent)
                        .lineLimit(1)

                    if isPrimary {
                        Text("PRIMARY")
                            .font(DarentsDesign.Typography.caption2)
                            .foregroundColor(DarentsDesign.Colors.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(DarentsDesign.Colors.accent.opacity(0.15))
                            .cornerRadius(4)
                    }
                }

                HStack(spacing: 24) {
                    Label("\(household.memberIds.count)", systemImage: "person.2.fill")
                        .font(DarentsDesign.Typography.caption)
                        .foregroundColor(DarentsDesign.Colors.secondaryText)
                    HouseholdPetCountLabel(householdId: household.id)
                        .font(DarentsDesign.Typography.caption)
                        .foregroundColor(DarentsDesign.Colors.secondaryText)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.qCaption)
                .foregroundColor(DarentsDesign.Colors.secondaryText)
        }
        .darentsCardStyle()
    }
}

// MARK: - Empty Households (Refined)

private struct RefinedEmptyHouseholdsView: View {
    let onCreate: () -> Void
    let onJoin: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Circle icon (inline version of DarentsCircleIcon)
            ZStack {
                Circle()
                    .fill(DarentsDesign.Gradients.subtle)
                    .frame(width: 96, height: 96)
                    .shadow(color: Color.black.opacity(0.2), radius: 12, x: 0, y: 6)
                
                Image(systemName: "house.fill")
                    .font(.quicksand(44, .bold))
                    .foregroundColor(.white)
            }
            .padding(.top, 24)

            VStack(spacing: 8) {
                Text("No Households Yet")
                    .font(DarentsDesign.Typography.title3)
                    .foregroundColor(DarentsDesign.Colors.brand)
                Text("Create or join a household to manage pets with others.")
                    .font(DarentsDesign.Typography.subheadline)
                    .foregroundColor(DarentsDesign.Colors.secondaryText)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 16) {
                DarentsButton("Create", icon: "plus", action: onCreate)
                
                DarentsButton("Join", icon: "person.badge.plus", action: onJoin)
            }
            .padding(.bottom, 24)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 24)
        .background(
            RoundedRectangle(cornerRadius: DarentsDesign.CornerRadius.lg)
                .fill(DarentsDesign.Colors.secondaryBackground)
                .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 4)
        )
    }
}

// MARK: - Edit Profile / Create/Join Household remain as previously defined

struct EditProfileView: View {
    @Environment(\.dismiss) var dismiss
    let userProfile: UserProfile?
    let humanProfile: HumanProfile?
    let onSave: (HumanProfile) -> Void

    @State private var name: String
    @State private var role: String
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?

    let roleOptions = ["Pet Parent", "Owner", "Caretaker", "Family Member", "Vet", "Walker", "Sitter"]

    init(userProfile: UserProfile?, humanProfile: HumanProfile?, onSave: @escaping (HumanProfile) -> Void) {
        self.userProfile = userProfile
        self.humanProfile = humanProfile
        self.onSave = onSave

        _name = State(initialValue: humanProfile?.name ?? userProfile?.displayName ?? "")
        _role = State(initialValue: humanProfile?.role ?? "Pet Parent")
    }

    // Extract the complex PhotosPicker content to help the compiler
    private var photoPickerContent: some View {
        HStack {
            if let image = selectedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 80, height: 80)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(DarentsDesign.Colors.accent, lineWidth: 3)
                    )
            } else {
                ZStack {
                    Circle()
                        .fill(DarentsDesign.Gradients.subtle)
                        .frame(width: 80, height: 80)

                    Text(String(name.prefix(1)))
                        .font(.quicksand(36, .bold))
                        .foregroundColor(.white)

                    Circle()
                        .fill(DarentsDesign.Colors.card)
                        .frame(width: 28, height: 28)
                        .overlay(
                            Image(systemName: "camera.fill")
                                .font(.quicksand(12))
                                .foregroundColor(DarentsDesign.Colors.accentBlue)
                        )
                        .offset(x: 25, y: 25)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(selectedImage != nil ? "Change Photo" : "Add Photo")
                    .font(.qHeadline)
                Text("Tap to select from library")
                    .font(.qCaption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.qCaption)
                .foregroundColor(.secondary)
        }
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section("Profile Photo") {
                    PhotosPicker(selection: $selectedItem, matching: .images, photoLibrary: .shared()) {
                        photoPickerContent
                    }
                    .onChange(of: selectedItem) { newItem in
                        Task { await loadImage(from: newItem) }
                    }
                }

                Section("Personal Information") {
                    TextField("Name", text: $name)

                    Picker("Role", selection: $role) {
                        ForEach(roleOptions, id: \.self) { option in
                            Text(option).tag(option)
                        }
                    }
                }

                Section {
                    Text("This information helps other household members know who you are and your role in caring for pets.")
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let profile = HumanProfile(
                            id: humanProfile?.id,
                            name: name,
                            role: role,
                            householdId: humanProfile?.householdId ?? userProfile?.primaryHouseholdId ?? "",
                            userId: userProfile?.id
                        )
                        onSave(profile)
                        dismiss()
                    }
                    .disabled(name.isEmpty)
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
}

struct CreateHouseholdView: View {
    @Environment(\.dismiss) var dismiss
    let onCreate: (String) -> Void

    @State private var householdName = ""

    var body: some View {
        NavigationView {
            Form {
                Section("Household Information") {
                    TextField("Household Name", text: $householdName)
                        .textInputAutocapitalization(.words)
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("What is a household?")
                            .font(.qSubheadline)
                            .fontWeight(.semibold)

                        Text("A household is a group of people who share responsibility for caring for pets. All members can log activities and view care history.")
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Create Household")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        onCreate(householdName)
                        dismiss()
                    }
                    .disabled(householdName.isEmpty)
                }
            }
        }
    }
}

struct JoinHouseholdView: View {
    @Environment(\.dismiss) var dismiss
    let onJoin: (String) -> Void

    @State private var inviteCode = ""

    var body: some View {
        NavigationView {
            Form {
                Section("Invite Code") {
                    TextField("Enter 6-digit code", text: $inviteCode)
                        .textInputAutocapitalization(.characters)
                        .onChange(of: inviteCode) { newValue in
                            inviteCode = newValue.uppercased()
                        }
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("How to join a household")
                            .font(.qSubheadline)
                            .fontWeight(.semibold)

                        Text("Ask the household creator for the 6-digit invite code. Once you join, you'll be able to see and log activities for all pets in that household.")
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Join Household")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Join") {
                        onJoin(inviteCode)
                        dismiss()
                    }
                    .disabled(inviteCode.count != 6)
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    ProfileManagementView()
}

