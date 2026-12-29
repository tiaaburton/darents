//
//  HouseholdDetailView.swift
//  DarentsApp
//
//  Created by Tia Burton on 1/10/26.
//

import SwiftUI

struct HouseholdDetailView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    let household: Household
    let onUpdate: () -> Void
    
    @State private var members: [HumanProfile] = []
    @State private var pets: [PetProfile] = []
    @State private var recentActivities: [ActivityLog] = []
    @State private var isLoading = true
    @State private var selectedTab: HouseholdTab = .overview
    @State private var showingInviteCode = false
    @State private var showingAddPet = false
    @State private var showingSettings = false
    @State private var showingLogActivity = false
    @State private var alertMessage = ""
    @State private var showingAlert = false
    
    enum HouseholdTab {
        case overview
        case members
        case pets
        case activities
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                LinearGradient(
                    colors: [DarentsDesign.Colors.card, DarentsDesign.Colors.cream],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Tab Picker
                    Picker("View", selection: $selectedTab) {
                        Text("Overview").tag(HouseholdTab.overview)
                        Text("Members").tag(HouseholdTab.members)
                        Text("Pets").tag(HouseholdTab.pets)
                        Text("Activity").tag(HouseholdTab.activities)
                    }
                    .pickerStyle(.segmented)
                    .padding()
                    
                    // Content
                    if isLoading {
                        ProgressView()
                            .frame(maxHeight: .infinity)
                    } else {
                        ScrollView {
                            switch selectedTab {
                            case .overview:
                                OverviewTabView(
                                    household: household,
                                    members: members,
                                    pets: pets,
                                    recentActivities: recentActivities,
                                    onShowInviteCode: { showingInviteCode = true }
                                )
                            case .members:
                                MembersTabView(
                                    members: members,
                                    household: household,
                                    onDataChanged: { loadData() }
                                )
                            case .pets:
                                PetsTabView(
                                    pets: pets,
                                    household: household,
                                    onAddPet: { showingAddPet = true },
                                    onDataChanged: { loadData() }
                                )
                            case .activities:
                                ActivitiesTabView(
                                    activities: recentActivities, 
                                    pets: pets,
                                    onLogActivity: { showingLogActivity = true }
                                )
                            }
                        }
                    }
                }
            }
            .navigationTitle(household.name)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            showingInviteCode = true
                        } label: {
                            Label("Show Invite Code", systemImage: "qrcode")
                        }
                        
                        Button {
                            showingSettings = true
                        } label: {
                            Label("Settings", systemImage: "gear")
                        }
                        
                        Divider()
                        
                        // Only show Leave if NOT creator or if creator with multiple members
                        if household.createdBy != firebaseManager.currentUserId || household.memberIds.count > 1 {
                            Button(role: .destructive) {
                                leaveHousehold()
                            } label: {
                                Label("Leave Household", systemImage: "rectangle.portrait.and.arrow.right")
                            }
                        }
                        
                        // Only show Delete if creator
                        if household.createdBy == firebaseManager.currentUserId {
                            Button(role: .destructive) {
                                deleteHousehold()
                            } label: {
                                Label("Delete Household", systemImage: "trash")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showingInviteCode) {
                InviteCodeView(inviteCode: household.inviteCode, householdName: household.name)
            }
            .sheet(isPresented: $showingAddPet) {
                AddHouseholdPetView(household: household) {
                    loadData()
                }
            }
            .sheet(isPresented: $showingLogActivity) {
                if pets.isEmpty {
                    Text("Add a pet first before logging activities")
                        .padding()
                } else {
                    LogHouseholdActivityView(household: household, pets: pets) {
                        loadData()
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                HouseholdSettingsView(household: household, onUpdate: {
                    loadData()
                    onUpdate()
                })
            }
            .alert("Household", isPresented: $showingAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(alertMessage)
            }
            .onAppear {
                loadData()
            }
        }
    }
    
    // MARK: - Data Loading
    
    private func loadData() {
        guard let householdId = household.id else { return }
        
        isLoading = true
        
        let group = DispatchGroup()
        
        // Load members
        group.enter()
        firebaseManager.fetchHouseholdMembers(householdId: householdId) { result in
            if case .success(let fetchedMembers) = result {
                self.members = fetchedMembers
            }
            group.leave()
        }
        
        // Load pets
        group.enter()
        firebaseManager.fetchHouseholdPets(householdId: householdId) { result in
            if case .success(let fetchedPets) = result {
                self.pets = fetchedPets
            }
            group.leave()
        }
        
        // Load recent activities
        group.enter()
        firebaseManager.fetchHouseholdActivities(householdId: householdId, limit: 20) { result in
            if case .success(let activities) = result {
                self.recentActivities = activities
            }
            group.leave()
        }
        
        group.notify(queue: .main) {
            self.isLoading = false
        }
    }
    
    // MARK: - Leave Household
    
    private func leaveHousehold() {
        guard let householdId = household.id else {
            alertMessage = "Error: Invalid household"
            showingAlert = true
            return
        }
        
        let isCreator = household.createdBy == firebaseManager.currentUserId
        let memberCount = household.memberIds.count
        
        // If creator and only member, they must use Delete instead
        if isCreator && memberCount == 1 {
            alertMessage = "You are the only member of this household. Please use 'Delete Household' instead of 'Leave Household' to remove it completely."
            showingAlert = true
            return
        }
        
        // Show confirmation alert
        let message: String
        if isCreator && memberCount > 1 {
            message = "You are the creator of this household. If you leave, ownership will be transferred to another member. Are you sure?"
        } else {
            message = "Are you sure you want to leave \(household.name)? You will lose access to all pets and activities in this household."
        }
        
        let alert = UIAlertController(
            title: "Leave Household",
            message: message,
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Leave", style: .destructive) { _ in
            self.performLeave(householdId: householdId)
        })
        
        // Present alert
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootViewController = windowScene.windows.first?.rootViewController {
            rootViewController.present(alert, animated: true)
        }
    }
    
    private func performLeave(householdId: String) {
        isLoading = true
        
        firebaseManager.leaveHousehold(householdId: householdId) { error in
            DispatchQueue.main.async {
                self.isLoading = false
                
                if let error = error {
                    self.alertMessage = "Failed to leave household: \(error.localizedDescription)"
                    self.showingAlert = true
                } else {
                    self.alertMessage = "Successfully left \(self.household.name)"
                    self.showingAlert = true
                    
                    // Notify parent to refresh and dismiss this view
                    self.onUpdate()
                    
                    // Dismiss after a short delay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        self.dismiss()
                    }
                }
            }
        }
    }
    
    // MARK: - Delete Household
    
    private func deleteHousehold() {
        guard let householdId = household.id else {
            alertMessage = "Error: Invalid household"
            showingAlert = true
            return
        }
        
        // Show confirmation alert
        let memberCount = household.memberIds.count
        let message = memberCount > 1 
            ? "This will remove all \(memberCount) members and permanently delete the household, all pets, and all activities. This cannot be undone. Are you sure?"
            : "This will permanently delete the household, all pets, and all activities. This cannot be undone. Are you sure?"
        
        let alert = UIAlertController(
            title: "Delete Household",
            message: message,
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { _ in
            self.performDelete(householdId: householdId)
        })
        
        // Present alert
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootViewController = windowScene.windows.first?.rootViewController {
            rootViewController.present(alert, animated: true)
        }
    }
    
    private func performDelete(householdId: String) {
        isLoading = true
        
        // Use the new deleteHouseholdCompletely function which properly deletes everything
        firebaseManager.deleteHouseholdCompletely(householdId: householdId) { error in
            DispatchQueue.main.async {
                self.isLoading = false
                
                if let error = error {
                    self.alertMessage = "Failed to delete household: \(error.localizedDescription)"
                    self.showingAlert = true
                } else {
                    self.alertMessage = "Household deleted successfully"
                    self.showingAlert = true
                    
                    // Notify parent to refresh and dismiss this view
                    self.onUpdate()
                    
                    // Dismiss after a short delay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        self.dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Overview Tab

struct OverviewTabView: View {
    let household: Household
    let members: [HumanProfile]
    let pets: [PetProfile]
    let recentActivities: [ActivityLog]
    let onShowInviteCode: () -> Void
    
    var body: some View {
        VStack(spacing: 20) {
            // Stats Cards
            HStack(spacing: 12) {
                StatsCard(
                    title: "Members",
                    value: "\(household.memberIds.count)",  // Use actual memberIds count, not fetched profiles
                    icon: "person.2.fill",
                    color: .blue
                )
                
                StatsCard(
                    title: "Pets",
                    value: "\(pets.count)",
                    icon: "pawprint.fill",
                    color: .orange
                )
                
                StatsCard(
                    title: "Activities",
                    value: "\(recentActivities.count)",
                    icon: "list.bullet.clipboard.fill",
                    color: .green
                )
            }
            .padding(.horizontal)
            
            // Invite Section
            Button(action: onShowInviteCode) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Invite Members")
                            .font(.qHeadline)
                            .foregroundColor(.primary)
                        
                        Text("Share the household invite code")
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "qrcode")
                        .font(.qTitle2)
                        .foregroundColor(.accentColor)
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(DarentsDesign.Colors.card)
                        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
                )
            }
            .padding(.horizontal)
            
            // Recent Activity Preview
            if !recentActivities.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Recent Activity")
                        .font(.qTitle3)
                        .fontWeight(.bold)
                        .padding(.horizontal)
                    
                    ForEach(recentActivities.prefix(5)) { activity in
                        if let pet = pets.first(where: { $0.id == activity.petId }) {
                            HouseholdActivityRow(activity: activity, petName: pet.name)
                                .padding(.horizontal)
                        }
                    }
                }
            }
        }
        .padding(.vertical)
    }
}

// MARK: - Stats Card

struct StatsCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.qTitle2)
                .foregroundColor(color)
            
            Text(value)
                .font(.qTitle2)
                .fontWeight(.bold)
            
            Text(title)
                .font(.qCaption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(DarentsDesign.Colors.card)
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        )
    }
}

// MARK: - Members Tab

struct MembersTabView: View {
    let members: [HumanProfile]
    let household: Household
    let onDataChanged: () -> Void
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var memberToRemove: HumanProfile?
    @State private var showingRemoveConfirmation = false
    @State private var showingAlert = false
    @State private var alertMessage = ""
    
    var body: some View {
        VStack(spacing: 16) {
            if members.isEmpty {
                Text("No members yet")
                    .foregroundColor(.secondary)
                    .padding(.vertical, 40)
            } else {
                ForEach(members) { member in
                    HouseholdMemberRow(
                        member: member,
                        isCreator: member.userId == household.createdBy,
                        isCurrentUser: member.userId == firebaseManager.currentUserId,
                        canRemove: household.createdBy == firebaseManager.currentUserId && member.userId != firebaseManager.currentUserId,
                        onRemove: {
                            memberToRemove = member
                            showingRemoveConfirmation = true
                        }
                    )
                }
            }
        }
        .padding()
        .confirmationDialog(
            "Remove Member",
            isPresented: $showingRemoveConfirmation,
            presenting: memberToRemove
        ) { member in
            Button("Remove \(member.name)", role: .destructive) {
                removeMember(member)
            }
            Button("Cancel", role: .cancel) {
                memberToRemove = nil
            }
        } message: { member in
            Text("Are you sure you want to remove \(member.name) from \(household.name)? They will lose access to all household pets and activities.")
        }
        .alert("Remove Member", isPresented: $showingAlert) {
            Button("OK", role: .cancel) {
                if !alertMessage.contains("Failed") {
                    onDataChanged()
                }
            }
        } message: {
            Text(alertMessage)
        }
    }
    
    private func removeMember(_ member: HumanProfile) {
        guard let householdId = household.id,
              let userId = member.userId else {
            alertMessage = "Error: Invalid member data"
            showingAlert = true
            return
        }
        
        firebaseManager.removeMemberFromHousehold(householdId: householdId, userId: userId) { error in
            DispatchQueue.main.async {
                if let error = error {
                    alertMessage = "Failed to remove member: \(error.localizedDescription)"
                } else {
                    alertMessage = "\(member.name) has been removed from the household"
                }
                showingAlert = true
                memberToRemove = nil
            }
        }
    }
}

// MARK: - Member Row

struct HouseholdMemberRow: View {
    let member: HumanProfile
    let isCreator: Bool
    let isCurrentUser: Bool
    let canRemove: Bool
    let onRemove: () -> Void
    
    var body: some View {
        HStack(spacing: 16) {
            // Avatar
            Circle()
                .fill(
                    LinearGradient(
                        colors: isCreator ? [.orange, .pink] : [.blue, .purple],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 50, height: 50)
                .overlay(
                    Text(String(member.name.prefix(1)))
                        .font(.qTitle3)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                )
            
            // Info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(member.name)
                        .font(.qHeadline)
                    
                    if isCurrentUser {
                        Text("You")
                            .font(.qCaption2)
                            .fontWeight(.bold)
                            .foregroundColor(DarentsDesign.Colors.brand)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.blue.opacity(0.15))
                            .cornerRadius(4)
                    }
                    
                    if isCreator {
                        Image(systemName: "crown.fill")
                            .font(.qCaption)
                            .foregroundColor(DarentsDesign.Colors.brand)
                    }
                }
                
                Text(member.role ?? "Member")
                    .font(.qSubheadline)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if canRemove {
                Button(action: onRemove) {
                    Image(systemName: "trash")
                        .font(.qBody)
                        .foregroundColor(DarentsDesign.Colors.destructive)
                }
                .buttonStyle(.plain)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(DarentsDesign.Colors.card)
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        )
    }
}

// MARK: - Pets Tab

struct PetsTabView: View {
    let pets: [PetProfile]
    let household: Household
    let onAddPet: () -> Void
    let onDataChanged: () -> Void
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var petToEdit: PetProfile?
    @State private var petToDelete: PetProfile?
    @State private var showingEditPet = false
    @State private var showingDeleteConfirmation = false
    @State private var showingAlert = false
    @State private var alertMessage = ""
    
    var body: some View {
        VStack(spacing: 16) {
            if pets.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "pawprint.circle")
                        .font(.quicksand(60))
                        .foregroundColor(.secondary)
                    
                    Text("No pets in this household yet")
                        .foregroundColor(.secondary)
                    
                    Button(action: onAddPet) {
                        Label("Add Pet", systemImage: "plus")
                            .font(.qHeadline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .cornerRadius(12)
                    }
                    .padding(.horizontal, 40)
                }
                .padding(.vertical, 40)
            } else {
                ForEach(pets) { pet in
                    HouseholdPetRow(
                        pet: pet,
                        onEdit: {
                            petToEdit = pet
                            showingEditPet = true
                        },
                        onDelete: {
                            petToDelete = pet
                            showingDeleteConfirmation = true
                        }
                    )
                }
                
                Button(action: onAddPet) {
                    Label("Add Another Pet", systemImage: "plus.circle.fill")
                        .font(.qHeadline)
                        .foregroundColor(.accentColor)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.accentColor.opacity(0.1))
                        .cornerRadius(12)
                }
            }
        }
        .padding()
        .sheet(isPresented: $showingEditPet) {
            if let pet = petToEdit {
                EditPetView(pet: pet) { updatedPet in
                    savePet(updatedPet)
                }
            }
        }
        .confirmationDialog(
            "Delete Pet",
            isPresented: $showingDeleteConfirmation,
            presenting: petToDelete
        ) { pet in
            Button("Delete \(pet.name)", role: .destructive) {
                deletePet(pet)
            }
            Button("Cancel", role: .cancel) {
                petToDelete = nil
            }
        } message: { pet in
            Text("Are you sure you want to delete \(pet.name)? This will also delete all associated activities. This action cannot be undone.")
        }
        .alert("Pet Management", isPresented: $showingAlert) {
            Button("OK", role: .cancel) {
                if !alertMessage.contains("Failed") {
                    onDataChanged()
                }
            }
        } message: {
            Text(alertMessage)
        }
    }
    
    private func savePet(_ pet: PetProfile) {
        firebaseManager.updatePet(pet: pet) { error in
            DispatchQueue.main.async {
                if let error = error {
                    alertMessage = "Failed to update pet: \(error.localizedDescription)"
                } else {
                    alertMessage = "\(pet.name) updated successfully!"
                }
                showingAlert = true
                petToEdit = nil
            }
        }
    }
    
    private func deletePet(_ pet: PetProfile) {
        guard let petId = pet.id,
              let householdId = household.id else {
            alertMessage = "Error: Invalid pet data"
            showingAlert = true
            return
        }
        
        firebaseManager.deletePetFromHousehold(petId: petId, householdId: householdId) { error in
            DispatchQueue.main.async {
                if let error = error {
                    alertMessage = "Failed to delete pet: \(error.localizedDescription)"
                } else {
                    alertMessage = "\(pet.name) has been deleted"
                }
                showingAlert = true
                petToDelete = nil
            }
        }
    }
}

// MARK: - Household Pet Row

struct HouseholdPetRow: View {
    let pet: PetProfile
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 16) {
            // Avatar
            Circle()
                .fill(
                    LinearGradient(
                        colors: [DarentsDesign.Colors.sage, DarentsDesign.Colors.dustyBlue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 50, height: 50)
                .overlay(
                    Text(String(pet.name.prefix(1)))
                        .font(.qTitle3)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                )
            
            // Info
            VStack(alignment: .leading, spacing: 4) {
                Text(pet.name)
                    .font(.qHeadline)
                
                HStack(spacing: 8) {
                    Text(pet.species)
                        .font(.qSubheadline)
                        .foregroundColor(.secondary)
                    
                    if let breed = pet.breed, !breed.isEmpty {
                        Text("•")
                            .foregroundColor(.secondary)
                        Text(breed)
                            .font(.qSubheadline)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Spacer()
            
            HStack(spacing: 12) {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.qBody)
                        .foregroundColor(DarentsDesign.Colors.brand)
                }
                .buttonStyle(.plain)
                
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.qBody)
                        .foregroundColor(DarentsDesign.Colors.destructive)
                }
                .buttonStyle(.plain)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(DarentsDesign.Colors.card)
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        )
    }
}

// MARK: - Activities Tab

struct ActivitiesTabView: View {
    let activities: [ActivityLog]
    let pets: [PetProfile]
    let onLogActivity: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            if activities.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.quicksand(60))
                        .foregroundColor(.secondary)
                    
                    Text("No activities yet")
                        .font(.qHeadline)
                        .foregroundColor(.secondary)
                    
                    Text("Activities logged by household members will appear here")
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    if !pets.isEmpty {
                        Button(action: onLogActivity) {
                            Label("Log Activity", systemImage: "plus")
                                .font(.qHeadline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.blue)
                                .cornerRadius(12)
                        }
                        .padding(.horizontal, 40)
                    }
                }
                .padding(.vertical, 40)
            } else {
                ForEach(activities) { activity in
                    if let pet = pets.first(where: { $0.id == activity.petId }) {
                        HouseholdActivityRow(activity: activity, petName: pet.name)
                    }
                }
                
                if !pets.isEmpty {
                    Button(action: onLogActivity) {
                        Label("Log New Activity", systemImage: "plus.circle.fill")
                            .font(.qHeadline)
                            .foregroundColor(.accentColor)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.accentColor.opacity(0.1))
                            .cornerRadius(12)
                    }
                }
            }
        }
        .padding()
    }
}

// MARK: - Activity Row

struct HouseholdActivityRow: View {
    let activity: ActivityLog
    let petName: String
    
    var body: some View {
        HStack(spacing: 12) {
            // Icon
            ZStack {
                Circle()
                    .fill(activity.type.color.opacity(0.15))
                    .frame(width: 44, height: 44)
                
                Image(systemName: activity.type.icon)
                    .font(.qBody)
                    .foregroundColor(activity.type.color)
            }
            
            // Info
            VStack(alignment: .leading, spacing: 4) {
                Text("\(activity.type.rawValue) - \(petName)")
                    .font(.qSubheadline)
                    .fontWeight(.semibold)
                
                Text(activity.timestamp, style: .relative)
                    .font(.qCaption)
                    .foregroundColor(.secondary)
                
                if !activity.notes.isEmpty {
                    Text(activity.notes)
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
            
            Spacer()
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(DarentsDesign.Colors.card)
                .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        )
    }
}

// MARK: - Invite Code View

struct InviteCodeView: View {
    @Environment(\.dismiss) var dismiss
    let inviteCode: String
    let householdName: String
    
    var body: some View {
        NavigationView {
            VStack(spacing: 32) {
                Spacer()
                
                // Household Icon
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [DarentsDesign.Colors.brand, DarentsDesign.Colors.sage],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 100, height: 100)
                    
                    Image(systemName: "house.fill")
                        .font(.quicksand(44))
                        .foregroundColor(.white)
                }
                
                // Household Name
                VStack(spacing: 8) {
                    Text(householdName)
                        .font(.qTitle2)
                        .fontWeight(.bold)
                    
                    Text("Share this code to invite members")
                        .font(.qSubheadline)
                        .foregroundColor(.secondary)
                }
                
                // Invite Code
                VStack(spacing: 12) {
                    Text(inviteCode)
                        .font(.quicksand(48, .bold))
                        .tracking(8)
                        .foregroundColor(.accentColor)
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.accentColor.opacity(0.1))
                        )
                    
                    Button {
                        UIPasteboard.general.string = inviteCode
                    } label: {
                        Label("Copy Code", systemImage: "doc.on.doc")
                            .font(.qHeadline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.accentColor)
                            .cornerRadius(12)
                    }
                }
                .padding(.horizontal, 40)
                
                Spacer()
            }
            .navigationTitle("Invite to Household")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Add Household Pet View

struct AddHouseholdPetView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    let household: Household
    let onComplete: () -> Void
    
    @State private var name = ""
    @State private var species = "Dog"
    @State private var breed = ""
    @State private var showingAlert = false
    @State private var alertMessage = ""
    
    let speciesOptions = ["Dog", "Cat", "Bird", "Rabbit", "Fish", "Hamster", "Guinea Pig", "Other"]
    
    var body: some View {
        NavigationView {
            Form {
                Section("Pet Information") {
                    TextField("Name", text: $name)
                    
                    Picker("Species", selection: $species) {
                        ForEach(speciesOptions, id: \.self) { option in
                            Text(option).tag(option)
                        }
                    }
                    
                    TextField("Breed (Optional)", text: $breed)
                }
                
                Section {
                    Text("This pet will be added to the \(household.name) household and visible to all members.")
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Add Pet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        savePet()
                    }
                    .disabled(name.isEmpty)
                }
            }
            .alert("Add Pet", isPresented: $showingAlert) {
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
    
    private func savePet() {
        guard let householdId = household.id else { return }
        
        let pet = PetProfile(
            name: name,
            species: species,
            breed: breed.isEmpty ? nil : breed,
            householdId: householdId
        )
        
        firebaseManager.addPetToHousehold(pet: pet, householdId: householdId) { error in
            DispatchQueue.main.async {
                if let error = error {
                    alertMessage = "Failed to add pet: \(error.localizedDescription)"
                } else {
                    alertMessage = "\(name) added successfully!"
                }
                showingAlert = true
            }
        }
    }
}

// MARK: - Household Settings View

struct HouseholdSettingsView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    let household: Household
    let onUpdate: () -> Void
    
    @State private var settings: HouseholdSettings
    @State private var showingAlert = false
    @State private var alertMessage = ""
    
    init(household: Household, onUpdate: @escaping () -> Void) {
        self.household = household
        self.onUpdate = onUpdate
        _settings = State(initialValue: household.settings ?? HouseholdSettings())
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section("Permissions") {
                    Toggle("Members can add pets", isOn: $settings.allowMembersToAddPets)
                    Toggle("Members can invite others", isOn: $settings.allowMembersToInviteOthers)
                }
                
                Section("Notifications") {
                    Toggle("Enable notifications", isOn: $settings.notificationsEnabled)
                }
                
                Section {
                    Text("These settings control what members of this household can do.")
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Household Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveSettings()
                    }
                }
            }
            .alert("Settings", isPresented: $showingAlert) {
                Button("OK", role: .cancel) {
                    if alertMessage.contains("success") {
                        onUpdate()
                        dismiss()
                    }
                }
            } message: {
                Text(alertMessage)
            }
        }
    }
    
    private func saveSettings() {
        guard let householdId = household.id else { return }
        
        firebaseManager.updateHouseholdSettings(householdId: householdId, settings: settings) { error in
            DispatchQueue.main.async {
                if let error = error {
                    alertMessage = "Failed to save settings: \(error.localizedDescription)"
                } else {
                    alertMessage = "Settings saved successfully!"
                }
                showingAlert = true
            }
        }
    }
}

// MARK: - Log Household Activity View

struct LogHouseholdActivityView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    let household: Household
    let pets: [PetProfile]
    let onComplete: () -> Void
    
    @State private var selectedPet: PetProfile?
    @State private var selectedActivityType: ActivityType = .food
    @State private var notes = ""
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var isLoading = false
    
    var body: some View {
        NavigationView {
            Form {
                Section("Pet") {
                    Picker("Select Pet", selection: $selectedPet) {
                        Text("Choose a pet").tag(nil as PetProfile?)
                        ForEach(pets) { pet in
                            Text(pet.name).tag(pet as PetProfile?)
                        }
                    }
                }
                
                Section("Activity") {
                    Picker("Type", selection: $selectedActivityType) {
                        ForEach([
                            ActivityType.food,
                            ActivityType.walk,
                            ActivityType.play,
                            ActivityType.grooming,
                            ActivityType.vet,
                            ActivityType.medication,
                            ActivityType.other
                        ], id: \.self) { type in
                            Label(type.rawValue, systemImage: type.icon)
                                .tag(type)
                        }
                    }
                    
                    TextField("Notes (optional)", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
                
                Section {
                    Text("This activity will be visible to all household members")
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Log Activity")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log") {
                        logActivity()
                    }
                    .disabled(selectedPet == nil || isLoading)
                }
            }
            .alert("Log Activity", isPresented: $showingAlert) {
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
    
    private func logActivity() {
        guard let pet = selectedPet,
              let petId = pet.id,
              let householdId = household.id else {
            alertMessage = "Please select a pet"
            showingAlert = true
            return
        }
        
        isLoading = true
        
        let activity = ActivityLog(
            type: selectedActivityType,
            timestamp: Date(),
            notes: notes,
            petId: petId,
            householdId: householdId,
            performedByUserId: firebaseManager.currentUserId
        )
        
        firebaseManager.createHouseholdActivity(activity: activity, householdId: householdId) { error in
            DispatchQueue.main.async {
                isLoading = false
                
                if let error = error {
                    alertMessage = "Failed to log activity: \(error.localizedDescription)"
                } else {
                    alertMessage = "Activity logged successfully!"
                }
                showingAlert = true
            }
        }
    }
}

// MARK: - Edit Pet View

struct EditPetView: View {
    @Environment(\.dismiss) var dismiss
    let pet: PetProfile
    let onSave: (PetProfile) -> Void
    
    @State private var name: String
    @State private var species: String
    @State private var breed: String
    @State private var birthdate: Date?
    @State private var weight: String
    @State private var hasBirthdate: Bool
    
    let speciesOptions = ["Dog", "Cat", "Bird", "Rabbit", "Fish", "Hamster", "Guinea Pig", "Other"]
    
    init(pet: PetProfile, onSave: @escaping (PetProfile) -> Void) {
        self.pet = pet
        self.onSave = onSave
        
        _name = State(initialValue: pet.name)
        _species = State(initialValue: pet.species)
        _breed = State(initialValue: pet.breed ?? "")
        _birthdate = State(initialValue: pet.birthdate)
        _weight = State(initialValue: pet.weight != nil ? String(format: "%.1f", pet.weight!) : "")
        _hasBirthdate = State(initialValue: pet.birthdate != nil)
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section("Pet Information") {
                    TextField("Name", text: $name)
                    
                    Picker("Species", selection: $species) {
                        ForEach(speciesOptions, id: \.self) { option in
                            Text(option).tag(option)
                        }
                    }
                    
                    TextField("Breed (Optional)", text: $breed)
                }
                
                Section("Additional Details") {
                    Toggle("Has Birthdate", isOn: $hasBirthdate)
                    
                    if hasBirthdate {
                        DatePicker("Birthdate", selection: Binding(
                            get: { birthdate ?? Date() },
                            set: { birthdate = $0 }
                        ), displayedComponents: .date)
                    }
                    
                    TextField("Weight (lbs, optional)", text: $weight)
                        .keyboardType(.decimalPad)
                }
            }
            .navigationTitle("Edit Pet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var updatedPet = pet
                        updatedPet.name = name
                        updatedPet.species = species
                        updatedPet.breed = breed.isEmpty ? nil : breed
                        updatedPet.birthdate = hasBirthdate ? birthdate : nil
                        updatedPet.weight = Double(weight)
                        
                        onSave(updatedPet)
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    HouseholdDetailView(
        household: Household(
            name: "Smith Family",
            createdBy: "user123",
            memberIds: ["user123"],
            inviteCode: "ABC123"
        ),
        onUpdate: {}
    )
}
