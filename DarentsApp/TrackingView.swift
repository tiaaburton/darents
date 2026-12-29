//
//  TrackingView.swift
//  DarentsApp
//
//  Created by Tia Burton on 1/10/26.
//

import SwiftUI

struct TrackingView: View {
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var selectedPet: PetProfile?
    @State private var pets: [PetProfile] = []
    @State private var isPetPickerOpen = false
    @State private var activities: [ActivityLog] = []
    @State private var selectedActivityType: ActivityType?
    @State private var viewMode: ViewMode = .timeline
    @State private var isLoadingActivities = false
    @State private var currentHousehold: Household?
    @State private var householdMembers: [HumanProfile] = []
    @State private var activityToEdit: ActivityLog?
    @State private var activityToDelete: ActivityLog?
    @State private var showingDeleteConfirmation = false
    @State private var showingEditSheet = false
    @State private var showAllDogs = false // New: Track if showing all dogs
    
    enum ViewMode {
        case timeline
        case calendar
    }
    
    // Computed property for display name
    var displayTitle: String {
        if showAllDogs && pets.count > 1 {
            return "All Dogs"
        } else if let selectedPet = selectedPet {
            return selectedPet.name
        }
        return "Track"
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                // Background gradient
                LinearGradient(
                    colors: [DarentsDesign.Colors.card, DarentsDesign.Colors.cream],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Modern Header: Dropdown + Add Button
                    if !pets.isEmpty {
                        HStack(spacing: 12) {
                            // Stylish Pet Selector — custom dropdown for 2+ dogs, plain title for one
                            if pets.count > 1 {
                                Button {
                                    withAnimation(DarentsDesign.Animations.spring) {
                                        isPetPickerOpen.toggle()
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        Text(displayTitle)
                                            .font(.qLargeTitle)
                                            .foregroundColor(DarentsDesign.Colors.brand)
                                            .animation(DarentsDesign.Animations.spring, value: displayTitle)

                                        Image(systemName: "chevron.down")
                                            .font(.qTitle3)
                                            .foregroundColor(DarentsDesign.Colors.brand)
                                            .rotationEffect(.degrees(isPetPickerOpen ? 180 : 0))
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            } else {
                                Text(displayTitle)
                                    .font(.qLargeTitle)
                                    .foregroundColor(DarentsDesign.Colors.brand)
                            }

                            Spacer()
                            
                            // Add Activity Button (only when pet is selected)
                            if selectedPet != nil {
                                Menu {
                                    ForEach(ActivityType.allCases, id: \.self) { type in
                                        Button {
                                            selectedActivityType = type
                                        } label: {
                                            Label(type.rawValue, systemImage: type.icon)
                                        }
                                    }
                                } label: {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.qTitle2)
                                        .symbolRenderingMode(.hierarchical)
                                        .foregroundColor(.accentColor)
                                }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top, 8)
                        .padding(.bottom, 12)
                        .background(DarentsDesign.Colors.card)
                    }
                    
                    if let selectedPet = selectedPet {
                        // View Mode Picker
                        Picker("View Mode", selection: $viewMode) {
                            Label("Timeline", systemImage: "list.bullet").tag(ViewMode.timeline)
                            Label("Calendar", systemImage: "calendar").tag(ViewMode.calendar)
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                        
                        // Activities View
                        if isLoadingActivities {
                            ProgressView()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else if activities.isEmpty {
                            EmptyActivitiesView()
                                .onAppear {
                                    print("⚠️ UI: EmptyActivitiesView is showing")
                                    print("   - activities.count = \(activities.count)")
                                    print("   - This means activities array is empty!")
                                }
                        } else {
                            if viewMode == .timeline {
                                ActivitiesTimelineView(
                                    activities: activities,
                                    pet: selectedPet,
                                    showAllDogs: showAllDogs,
                                    pets: pets,
                                    onEdit: { activity in
                                        activityToEdit = activity
                                    },
                                    onDelete: { activity in
                                        activityToDelete = activity
                                        showingDeleteConfirmation = true
                                    }
                                )
                                .onAppear {
                                    print("📱 UI: Showing Timeline with \(activities.count) activities")
                                }
                            } else {
                                ActivitiesCalendarView(
                                    activities: activities,
                                    pet: selectedPet,
                                    showAllDogs: showAllDogs,
                                    pets: pets,
                                    onEdit: { activity in
                                        activityToEdit = activity
                                    },
                                    onDelete: { activity in
                                        activityToDelete = activity
                                        showingDeleteConfirmation = true
                                    }
                                )
                                .onAppear {
                                    print("📅 UI: Showing Calendar with \(activities.count) activities")
                                }
                            }
                        }
                    } else if pets.isEmpty {
                        EmptyPetsView()
                    } else {
                        Spacer()
                        Text("Select a pet to view activities")
                            .font(.qSubheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                }

                // Custom, on-theme pet selector dropdown (only for multi-dog households)
                if isPetPickerOpen && pets.count > 1 {
                    petPickerOverlay
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarHidden(true)
            .onAppear {
                loadPets()
            }
            .onChange(of: selectedPet) { _ in
                loadActivities()
            }
            .onChange(of: showAllDogs) { _ in
                loadActivities()
            }
            // Household details load in parallel with pets; whichever finishes last
            // must (re)trigger the activity fetch, otherwise activities can stay empty
            // on cold launch (loadActivities requires currentHousehold?.id).
            .onChange(of: currentHousehold?.id) { _ in
                loadActivities()
            }
            .sheet(item: $selectedActivityType) { activityType in
                if let pet = selectedPet {
                    ActivityFormView(
                        pet: pet,
                        activityType: activityType,
                        onSave: handleActivitySubmit
                    )
                } else {
                    // Fallback if pet somehow becomes nil
                    Text("Please select a pet first")
                        .foregroundColor(.secondary)
                        .padding()
                }
            }
            .sheet(item: $activityToEdit) { activity in
                if let pet = selectedPet {
                    EditActivityFormView(
                        activity: activity,
                        pet: pet,
                        onSave: { type, notes, timestamp in
                            handleActivityUpdate(activity: activity, type: type, notes: notes, timestamp: timestamp)
                        }
                    )
                }
            }
            .confirmationDialog(
                "Delete Activity",
                isPresented: $showingDeleteConfirmation,
                presenting: activityToDelete
            ) { activity in
                Button("Delete", role: .destructive) {
                    handleActivityDelete()
                }
                Button("Cancel", role: .cancel) {
                    activityToDelete = nil
                }
            } message: { activity in
                Text("Are you sure you want to delete this \(activity.type.rawValue) activity? This action cannot be undone.")
            }
        }
    }

    // MARK: - Custom Pet Selector

    private var petPickerOverlay: some View {
        ZStack(alignment: .top) {
            // Tap-to-dismiss scrim
            Color.black.opacity(0.12)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(DarentsDesign.Animations.spring) { isPetPickerOpen = false }
                }

            VStack(spacing: 0) {
                petPickerCard
                    .padding(.horizontal)
                Spacer()
            }
            .padding(.top, 54)
        }
        .transition(.opacity)
        .zIndex(1)
    }

    private var petPickerCard: some View {
        VStack(spacing: 0) {
            // "All Dogs" option
            petPickerRow(
                title: "All Dogs",
                subtitle: "\(pets.count) dogs",
                isSelected: showAllDogs,
                avatar: {
                    ZStack {
                        Circle().fill(DarentsDesign.Colors.honeyTint)
                        Image(systemName: "pawprint.2.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(DarentsDesign.Colors.brand)
                    }
                },
                action: {
                    showAllDogs = true
                    selectedPet = pets.first
                }
            )

            Divider().padding(.leading, 64)

            ForEach(Array(pets.enumerated()), id: \.element.id) { index, pet in
                petPickerRow(
                    title: pet.name,
                    subtitle: pet.breed,
                    isSelected: !showAllDogs && selectedPet == pet,
                    avatar: { petAvatar(pet) },
                    action: {
                        showAllDogs = false
                        selectedPet = pet
                    }
                )
                if index < pets.count - 1 {
                    Divider().padding(.leading, 64)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: DarentsDesign.CornerRadius.xl)
                .fill(DarentsDesign.Colors.card)
                .shadow(color: .black.opacity(0.14), radius: 22, x: 0, y: 12)
        )
    }

    private func petPickerRow<Avatar: View>(
        title: String,
        subtitle: String?,
        isSelected: Bool,
        @ViewBuilder avatar: () -> Avatar,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            withAnimation(DarentsDesign.Animations.spring) {
                action()
                isPetPickerOpen = false
            }
        } label: {
            HStack(spacing: 12) {
                avatar()
                    .frame(width: 40, height: 40)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.qBodySemibold)
                        .foregroundColor(DarentsDesign.Colors.label)
                    if let subtitle = subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.qCaption)
                            .foregroundColor(DarentsDesign.Colors.secondaryLabel)
                    }
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(DarentsDesign.Colors.brand)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func petAvatar(_ pet: PetProfile) -> some View {
        ZStack {
            Circle().fill(DarentsDesign.Colors.honeyTint)
            if let urlString = pet.imageURL, let url = URL(string: urlString) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(DarentsDesign.Colors.brand)
                }
            } else {
                Image(systemName: "pawprint.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DarentsDesign.Colors.brand)
            }
        }
        .clipShape(Circle())
    }

    private func loadPets() {
        guard let userId = firebaseManager.currentUserId else {
            print("❌ DEBUG loadPets: No current user ID")
            return
        }
        
        print("✅ DEBUG loadPets: Starting, user ID: \(userId)")
        
        // First, get user's primary household
        firebaseManager.fetchUserData(userId: userId) { userProfile, _, error in
            if let error = error {
                print("❌ DEBUG: Error loading user profile: \(error.localizedDescription)")
                return
            }
            
            print("✅ DEBUG: User profile loaded")
            print("   - Primary household ID: \(userProfile?.primaryHouseholdId ?? "NONE")")
            
            guard let primaryHouseholdId = userProfile?.primaryHouseholdId else {
                print("❌ DEBUG: No primary household set - user needs to create/join a household")
                DispatchQueue.main.async {
                    self.pets = []
                }
                return
            }
            
            // Load household details
            firebaseManager.fetchHousehold(householdId: primaryHouseholdId) { result in
                if case .success(let household) = result {
                    print("✅ DEBUG: Household loaded: \(household.name)")
                    DispatchQueue.main.async {
                        self.currentHousehold = household
                    }
                } else if case .failure(let error) = result {
                    print("❌ DEBUG: Error loading household: \(error.localizedDescription)")
                }
            }
            
            // Load household members
            firebaseManager.fetchHouseholdMembers(householdId: primaryHouseholdId) { result in
                if case .success(let members) = result {
                    print("✅ DEBUG: Loaded \(members.count) household members")
                    DispatchQueue.main.async {
                        self.householdMembers = members
                    }
                }
            }
            
            // Load pets from the household
            firebaseManager.fetchHouseholdPets(householdId: primaryHouseholdId) { result in
                DispatchQueue.main.async {
                    switch result {
                    case .success(let petProfiles):
                        print("✅ DEBUG: Loaded \(petProfiles.count) pets")
                        petProfiles.forEach { pet in
                            print("   - \(pet.name), ID: \(pet.id ?? "no-id")")
                        }
                        
                        self.pets = petProfiles
                        if self.selectedPet == nil && !petProfiles.isEmpty {
                            self.selectedPet = petProfiles.first
                            print("✅ DEBUG: Auto-selected pet: \(petProfiles.first?.name ?? "none")")
                            self.loadActivities()
                        }
                    case .failure(let error):
                        print("❌ DEBUG: Error loading household pets: \(error.localizedDescription)")
                        self.pets = []
                    }
                }
            }
        }
    }
    
    private func loadActivities() {
        print("🔍 DEBUG: loadActivities() called")
        print("   - Thread: \(Thread.isMainThread ? "Main" : "Background")")
        print("   - Show All Dogs: \(showAllDogs)")
        
        guard let householdId = currentHousehold?.id else {
            print("❌ DEBUG loadActivities: Missing household ID")
            DispatchQueue.main.async {
                self.activities = []
            }
            return
        }
        
        // If showing all dogs, we don't need a specific pet selected
        if showAllDogs {
            print("✅ DEBUG loadActivities: Loading ALL pet activities")
            print("   - Household ID: \(householdId)")
            print("   - Number of pets: \(pets.count)")
            
            isLoadingActivities = true
            
            // Fetch all household activities without filtering by pet
            firebaseManager.fetchHouseholdActivities(householdId: householdId, limit: 100) { result in
                DispatchQueue.main.async {
                    switch result {
                    case .success(let allActivities):
                        print("✅ DEBUG: Fetched \(allActivities.count) total activities for all dogs")
                        
                        // Filter to only include activities for pets we have
                        let petIds = Set(self.pets.compactMap { $0.id })
                        let filtered = allActivities.filter { petIds.contains($0.petId) }
                        
                        print("✅ DEBUG: After filtering, \(filtered.count) activities match our pets")
                        self.activities = filtered
                        
                    case .failure(let error):
                        print("❌ DEBUG: Error loading all activities: \(error.localizedDescription)")
                        self.activities = []
                    }
                    self.isLoadingActivities = false
                }
            }
            return
        }
        
        // Original single-pet logic
        guard let pet = selectedPet,
              let petId = pet.id else {
            print("❌ DEBUG loadActivities: Missing required data")
            print("   - selectedPet: \(selectedPet?.name ?? "nil")")
            print("   - petId: \(selectedPet?.id ?? "nil")")
            DispatchQueue.main.async {
                self.activities = []
            }
            return
        }
        
        print("✅ DEBUG loadActivities: Starting fetch")
        print("   - Pet: \(pet.name)")
        print("   - Pet ID: \(petId)")
        print("   - Household ID: \(householdId)")
        
        isLoadingActivities = true
        
        // Fetch all household activities and filter by pet
        firebaseManager.fetchHouseholdActivities(householdId: householdId, limit: 100) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let allActivities):
                    print("✅ DEBUG: Fetched \(allActivities.count) total household activities")
                    
                    // Filter activities for the selected pet
                    let filtered = allActivities.filter { $0.petId == petId }
                    print("✅ DEBUG: After filtering, \(filtered.count) activities for \(pet.name)")
                    
                    self.activities = filtered
                    print("✅ DEBUG: Activities array updated with \(self.activities.count) items")
                case .failure(let error):
                    print("❌ DEBUG: Error loading activities: \(error.localizedDescription)")
                    self.activities = []
                }
                self.isLoadingActivities = false
            }
        }
    }
    
    private func handleActivitySubmit(type: ActivityType, notes: String, timestamp: Date) {
        guard let pet = selectedPet,
              let petId = pet.id,  // Now just a string, no UUID conversion!
              let householdId = currentHousehold?.id else {
            print("❌ DEBUG handleActivitySubmit: Missing required data")
            print("   - selectedPet: \(selectedPet?.name ?? "nil")")
            print("   - petId: \(selectedPet?.id ?? "nil")")
            print("   - householdId: \(currentHousehold?.id ?? "nil")")
            return
        }
        
        print("✅ DEBUG handleActivitySubmit: Creating activity")
        print("   - Type: \(type.rawValue)")
        print("   - Pet: \(pet.name)")
        print("   - Pet ID: '\(petId)'")
        print("   - Household ID: '\(householdId)'")
        print("   - Timestamp: \(timestamp)")
        print("   - Notes: '\(notes)'")
        
        let activity = ActivityLog(
            type: type,
            timestamp: timestamp,  // Use the provided timestamp instead of Date()
            notes: notes,
            petId: petId,  // Direct string, no conversion needed!
            householdId: householdId,
            performedByUserId: firebaseManager.currentUserId
        )
        
        firebaseManager.createHouseholdActivity(activity: activity, householdId: householdId) { error in
            if let error = error {
                print("❌ DEBUG: Error creating activity: \(error.localizedDescription)")
                DispatchQueue.main.async {
                    // TODO: Show error alert to user
                }
            } else {
                print("✅ DEBUG: Activity created successfully!")
                print("   - Triggering immediate reload...")
                // Reload immediately after successful save
                DispatchQueue.main.async {
                    self.loadActivities()
                }
                
                // Also schedule a backup reload after a delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    print("🔄 DEBUG: Backup reload after 1 second")
                    self.loadActivities()
                }
            }
        }
        
        // Clear the selected activity type to dismiss the sheet
        selectedActivityType = nil
    }
    
    private func handleActivityUpdate(activity: ActivityLog, type: ActivityType, notes: String, timestamp: Date) {
        guard (currentHousehold?.id) != nil else {
            print("❌ DEBUG handleActivityUpdate: Missing household ID")
            return
        }
        
        print("✅ DEBUG handleActivityUpdate: Updating activity")
        print("   - Activity ID: '\(activity.id ?? "nil")'")
        print("   - Type: \(type.rawValue)")
        print("   - Timestamp: \(timestamp)")
        
        var updatedActivity = activity
        updatedActivity.type = type
        updatedActivity.notes = notes
        updatedActivity.timestamp = timestamp
        
        firebaseManager.updateHouseholdActivity(activity: updatedActivity) { error in
            if let error = error {
                print("❌ DEBUG: Error updating activity: \(error.localizedDescription)")
            } else {
                print("✅ DEBUG: Activity updated successfully!")
                DispatchQueue.main.async {
                    self.loadActivities()
                }
            }
        }
        
        activityToEdit = nil
    }
    
    private func handleActivityDelete() {
        guard let activity = activityToDelete,
              let activityId = activity.id else {
            print("❌ DEBUG handleActivityDelete: No activity to delete")
            return
        }
        
        print("✅ DEBUG handleActivityDelete: Deleting activity")
        print("   - Activity ID: '\(activityId)'")
        
        firebaseManager.deleteHouseholdActivity(activityId: activityId) { error in
            if let error = error {
                print("❌ DEBUG: Error deleting activity: \(error.localizedDescription)")
            } else {
                print("✅ DEBUG: Activity deleted successfully!")
                DispatchQueue.main.async {
                    self.loadActivities()
                    self.activityToDelete = nil
                }
            }
        }
    }
}


// MARK: - Empty States

struct EmptyActivitiesView: View {
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            
            Image(systemName: "calendar.badge.clock")
                .font(.quicksand(70))
                .foregroundStyle(
                    LinearGradient(
                        colors: [DarentsDesign.Colors.brand, DarentsDesign.Colors.sage],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            
            VStack(spacing: 8) {
                Text("No Activities Yet")
                    .font(.qTitle2)
                    .fontWeight(.bold)
                
                Text("Tap the + button to log your first activity")
                    .font(.qSubheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            Spacer()
        }
        .padding()
    }
}

struct EmptyPetsView: View {
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            
            Image(systemName: "pawprint.circle.fill")
                .font(.quicksand(70))
                .foregroundStyle(
                    LinearGradient(
                        colors: [DarentsDesign.Colors.brand, DarentsDesign.Colors.coral],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            
            VStack(spacing: 8) {
                Text("No Pets Yet")
                    .font(.qTitle2)
                    .fontWeight(.bold)
                
                Text("Add a pet in the Pets tab to start tracking")
                    .font(.qSubheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            Spacer()
        }
        .padding()
    }
}

// MARK: - Activities Timeline View

struct ActivitiesTimelineView: View {
    let activities: [ActivityLog]
    let pet: PetProfile
    let showAllDogs: Bool
    let pets: [PetProfile]
    let onEdit: ((ActivityLog) -> Void)?
    let onDelete: ((ActivityLog) -> Void)?
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var householdMembers: [HumanProfile] = []
    
    // Helper to get pet name from ID
    func petName(for petId: String) -> String? {
        pets.first(where: { $0.id == petId })?.name
    }
    
    var groupedActivities: [(String, [ActivityLog])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: activities) { activity -> String in
            if calendar.isDateInToday(activity.timestamp) {
                return "Today"
            } else if calendar.isDateInYesterday(activity.timestamp) {
                return "Yesterday"
            } else {
                let formatter = DateFormatter()
                formatter.dateStyle = .medium
                return formatter.string(from: activity.timestamp)
            }
        }
        
        return grouped.sorted { first, second in
            if first.key == "Today" { return true }
            if second.key == "Today" { return false }
            if first.key == "Yesterday" { return true }
            if second.key == "Yesterday" { return false }
            return first.key > second.key
        }
    }
    
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(groupedActivities, id: \.0) { date, dateActivities in
                    VStack(alignment: .leading, spacing: 10) {
                        // Compact Date Header
                        HStack {
                            Text(date)
                                .font(.qSubheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            
                            Rectangle()
                                .fill(Color(.systemGray4))
                                .frame(height: 1)
                        }
                        .padding(.horizontal)
                        .padding(.top, date == "Today" ? 4 : 8)
                        
                        // Activities for this date
                        ForEach(dateActivities.sorted(by: { $0.timestamp > $1.timestamp })) { activity in
                            EnhancedActivityCard(
                                activity: activity,
                                pet: pet,
                                petName: showAllDogs ? petName(for: activity.petId) : nil,
                                performedByName: memberName(for: activity.performedByUserId),
                                onEdit: onEdit,
                                onDelete: onDelete
                            )
                            .padding(.horizontal)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    if let onDelete = onDelete {
                                        onDelete(activity)
                                    }
                                } label: {
                                    Label("Delete", systemImage: "trash.fill")
                                }
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                Button {
                                    if let onEdit = onEdit {
                                        onEdit(activity)
                                    }
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                .tint(DarentsDesign.Colors.brand)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 12)
        }
        .onAppear {
            print("📱 ActivitiesTimelineView appeared")
            print("   - Received \(activities.count) activities to display")
            print("   - Grouped into \(groupedActivities.count) date sections")
            loadHouseholdMembers()
        }
    }
    
    private func loadHouseholdMembers() {
        guard let userId = firebaseManager.currentUserId else { return }
        
        firebaseManager.fetchUserData(userId: userId) { userProfile, _, _ in
            guard let primaryHouseholdId = userProfile?.primaryHouseholdId else { return }
            
            firebaseManager.fetchHouseholdMembers(householdId: primaryHouseholdId) { result in
                if case .success(let members) = result {
                    DispatchQueue.main.async {
                        self.householdMembers = members
                    }
                }
            }
        }
    }
    
    private func memberName(for userId: String?) -> String? {
        guard let userId = userId else { return nil }
        return householdMembers.first(where: { $0.userId == userId })?.name
    }
}

// MARK: - Compact Activity Card

struct CompactActivityCard: View {
    let activity: ActivityLog
    let pet: PetProfile
    let performedByName: String?
    let onEdit: ((ActivityLog) -> Void)?
    let onDelete: ((ActivityLog) -> Void)?
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    var isCurrentUser: Bool {
        activity.performedByUserId == firebaseManager.currentUserId
    }
    
    // Parse structured data from notes (same as EnhancedActivityCard)
    var structuredData: [String: String] {
        var data: [String: String] = [:]
        let lines = activity.notes.components(separatedBy: "\n")
        
        for line in lines {
            if line.contains(":") {
                let parts = line.components(separatedBy: ": ")
                if parts.count == 2 {
                    data[parts[0].trimmingCharacters(in: .whitespaces)] = parts[1].trimmingCharacters(in: .whitespaces)
                }
            }
        }
        
        return data
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                // Compact Icon
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(
                            LinearGradient(
                                colors: [activity.type.color, activity.type.color.opacity(0.7)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: activity.type.icon)
                        .font(.quicksand(18))
                        .foregroundColor(.white)
                }
                
                // Content
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(activity.type.rawValue)
                            .font(.qSubheadline)
                            .fontWeight(.semibold)
                        
                        Spacer()
                        
                        // Menu for edit/delete
                        if let onEdit = onEdit, let onDelete = onDelete {
                            Menu {
                                Button {
                                    onEdit(activity)
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                
                                Divider()
                                
                                Button(role: .destructive) {
                                    onDelete(activity)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .foregroundColor(.secondary)
                                    .font(.qSubheadline)
                                    .padding(6)
                                    .contentShape(Rectangle())
                            }
                        }
                    }
                    
                    // Time and user info
                    HStack(spacing: 6) {
                        Text(activity.timestamp, style: .time)
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                        
                        if let performedByName = performedByName {
                            Text("•")
                                .font(.qCaption)
                                .foregroundColor(.secondary)
                            
                            HStack(spacing: 3) {
                                Image(systemName: "person.fill")
                                    .font(.quicksand(9))
                                Text(isCurrentUser ? "You" : performedByName)
                            }
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .padding(12)
            
            // Show key details inline if available
            if !structuredData.isEmpty {
                Divider()
                    .padding(.horizontal, 12)
                
                VStack(spacing: 6) {
                    // Show 1-2 most important fields inline
                    switch activity.type {
                    case .food:
                        if let amount = structuredData["Amount"] {
                            CompactDetailRow(icon: "scalemass", text: amount, color: .orange)
                        }
                    case .medication:
                        if let medication = structuredData["Medication Name"] {
                            CompactDetailRow(icon: "pills.circle.fill", text: medication, color: .red)
                        }
                    case .walk:
                        if let duration = structuredData["Duration"] {
                            CompactDetailRow(icon: "clock.fill", text: duration, color: .green)
                        }
                    case .vet:
                        if let vet = structuredData["Veterinarian"] {
                            CompactDetailRow(icon: "cross.case.fill", text: vet, color: .purple)
                        }
                    case .grooming:
                        if let service = structuredData["Service"] {
                            CompactDetailRow(icon: "sparkles", text: service, color: .blue)
                        }
                    case .play:
                        if let activity = structuredData["Activity"] {
                            CompactDetailRow(icon: "figure.play", text: activity, color: .pink)
                        }
                    case .other:
                        if let activity = structuredData["Activity"] {
                            CompactDetailRow(icon: "text.alignleft", text: activity, color: .gray)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
        .background(DarentsDesign.Colors.card)
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.04), radius: 4, x: 0, y: 2)
    }
}

// MARK: - Compact Detail Row

struct CompactDetailRow: View {
    let icon: String
    let text: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.qCaption2)
                .foregroundColor(color)
                .frame(width: 16)
            
            Text(text)
                .font(.qCaption)
                .foregroundColor(.primary)
            
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.08))
        .cornerRadius(6)
    }
}

// MARK: - Activity Card

struct ActivityCard: View {
    let activity: ActivityLog
    let pet: PetProfile
    
    var body: some View {
        HStack(spacing: 16) {
            // Icon
            ZStack {
                Circle()
                    .fill(activity.type.color.opacity(0.15))
                    .frame(width: 50, height: 50)
                
                Image(systemName: activity.type.icon)
                    .font(.qTitle3)
                    .foregroundColor(activity.type.color)
            }
            
            // Content
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(activity.type.rawValue)
                        .font(.qHeadline)
                    
                    Spacer()
                    
                    Text(activity.timestamp, style: .time)
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                }
                
                if !activity.notes.isEmpty {
                    Text(activity.notes)
                        .font(.qSubheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(3)
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(DarentsDesign.Colors.card)
                .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
        )
    }
}

// MARK: - Enhanced Activity Card

struct EnhancedActivityCard: View {
    let activity: ActivityLog
    let pet: PetProfile
    let petName: String? // Optional: show pet name when viewing all dogs
    let performedByName: String?
    let onEdit: ((ActivityLog) -> Void)?
    let onDelete: ((ActivityLog) -> Void)?
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var showingMenu = false
    
    var isCurrentUser: Bool {
        activity.performedByUserId == firebaseManager.currentUserId
    }
    
    // Parse structured data from notes
    var structuredData: [String: String] {
        var data: [String: String] = [:]
        let lines = activity.notes.components(separatedBy: "\n")
        
        for line in lines {
            if line.contains(":") {
                let parts = line.components(separatedBy: ": ")
                if parts.count == 2 {
                    data[parts[0].trimmingCharacters(in: .whitespaces)] = parts[1].trimmingCharacters(in: .whitespaces)
                }
            }
        }
        
        return data
    }
    
    var additionalNotes: String? {
        if let notesSection = structuredData["Notes"], !notesSection.isEmpty {
            return notesSection
        }
        return nil
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header Section
            HStack(spacing: 12) {
                // Icon with gradient
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [activity.type.color, activity.type.color.opacity(0.7)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 54, height: 54)
                        .shadow(color: activity.type.color.opacity(0.3), radius: 6, x: 0, y: 3)
                    
                    Image(systemName: activity.type.icon)
                        .font(.qTitle3)
                        .foregroundColor(.white)
                }
                
                // Title and metadata
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(activity.type.rawValue)
                            .font(.qHeadline)
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        // Menu
                        if let onEdit = onEdit, let onDelete = onDelete {
                            Menu {
                                Button {
                                    onEdit(activity)
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                
                                Divider()
                                
                                Button(role: .destructive) {
                                    onDelete(activity)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle.fill")
                                    .foregroundColor(.secondary)
                                    .font(.qTitle3)
                            }
                        }
                    }
                    
                    // Time and performer info
                    HStack(spacing: 6) {
                        HStack(spacing: 3) {
                            Image(systemName: "clock")
                                .font(.qCaption2)
                            Text(activity.timestamp, style: .time)
                        }
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                        
                        if let performedByName = performedByName {
                            Text("•")
                                .foregroundColor(.secondary)
                                .font(.qCaption)
                            
                            HStack(spacing: 3) {
                                Image(systemName: "person.fill")
                                    .font(.quicksand(9))
                                Text(isCurrentUser ? "You" : performedByName)
                            }
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .padding()
            
            // Structured Data Section (if available)
            if !structuredData.isEmpty {
                Divider()
                    .padding(.horizontal)
                
                VStack(spacing: 8) {
                    // Display structured fields based on activity type
                    switch activity.type {
                    case .food:
                        FoodActivityDetails(data: structuredData)
                    case .medication:
                        MedicationActivityDetails(data: structuredData)
                    case .walk:
                        WalkActivityDetails(data: structuredData)
                    case .vet:
                        VetActivityDetails(data: structuredData)
                    case .grooming:
                        GroomingActivityDetails(data: structuredData)
                    case .play:
                        PlayActivityDetails(data: structuredData)
                    case .other:
                        OtherActivityDetails(data: structuredData)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 12)
            }
            
            // Additional Notes Section
            if let notes = additionalNotes {
                Divider()
                    .padding(.horizontal)
                
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "note.text")
                            .font(.qCaption)
                            .foregroundColor(.secondary)
                        Text("Notes")
                            .font(.qCaption)
                            .fontWeight(.semibold)
                            .foregroundColor(.secondary)
                    }
                    
                    Text(notes)
                        .font(.qSubheadline)
                        .foregroundColor(.primary)
                        .lineLimit(4)
                }
                .padding(.horizontal)
                .padding(.vertical, 12)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(DarentsDesign.Colors.card)
                .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: 4)
        )
    }
}

// MARK: - Activity Type Detail Views

struct FoodActivityDetails: View {
    let data: [String: String]
    
    var body: some View {
        HStack(spacing: 16) {
            if let foodType = data["Food Type"] {
                DetailBadge(icon: "fork.knife.circle.fill", label: "Type", value: foodType, color: .orange)
            }
            
            if let amount = data["Amount"] {
                DetailBadge(icon: "scalemass", label: "Amount", value: amount, color: .orange)
            }
        }
    }
}

struct MedicationActivityDetails: View {
    let data: [String: String]
    
    var body: some View {
        VStack(spacing: 10) {
            if let medication = data["Medication Name"] {
                HStack {
                    Image(systemName: "pills.circle.fill")
                        .foregroundColor(DarentsDesign.Colors.destructive)
                    Text(medication)
                        .font(.qSubheadline)
                        .fontWeight(.semibold)
                    Spacer()
                }
            }
            
            HStack(spacing: 16) {
                if let dosage = data["Dosage"] {
                    DetailBadge(icon: "drop.fill", label: "Dosage", value: dosage, color: .red)
                }
                
                if let administeredBy = data["Administered By"] {
                    DetailBadge(icon: "person.fill", label: "Given By", value: administeredBy, color: .red)
                }
            }
        }
    }
}

struct WalkActivityDetails: View {
    let data: [String: String]
    
    var body: some View {
        HStack(spacing: 16) {
            if let duration = data["Duration"] {
                DetailBadge(icon: "clock.fill", label: "Duration", value: duration, color: .green)
            }
            
            if let distance = data["Distance"] {
                DetailBadge(icon: "map.fill", label: "Distance", value: distance, color: .green)
            }
        }
    }
}

struct VetActivityDetails: View {
    let data: [String: String]
    
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 16) {
                if let vet = data["Veterinarian"] {
                    DetailBadge(icon: "cross.case.fill", label: "Vet", value: vet, color: .purple)
                }
                
                if let reason = data["Reason"] {
                    DetailBadge(icon: "stethoscope", label: "Reason", value: reason, color: .purple)
                }
            }
            
            if let nextVisit = data["Next Visit"] {
                HStack {
                    Image(systemName: "calendar.badge.clock")
                        .foregroundColor(DarentsDesign.Colors.plum)
                        .font(.qCaption)
                    Text("Next Visit: \(nextVisit)")
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                    Spacer()
                }
            }
        }
    }
}

struct GroomingActivityDetails: View {
    let data: [String: String]
    
    var body: some View {
        HStack(spacing: 16) {
            if let service = data["Service"] {
                DetailBadge(icon: "sparkles", label: "Service", value: service, color: .blue)
            }
            
            if let groomer = data["Groomer"] {
                DetailBadge(icon: "scissors", label: "Groomer", value: groomer, color: .blue)
            }
        }
    }
}

struct PlayActivityDetails: View {
    let data: [String: String]
    
    var body: some View {
        HStack(spacing: 16) {
            if let activity = data["Activity"] {
                DetailBadge(icon: "figure.play", label: "Activity", value: activity, color: .pink)
            }
            
            if let duration = data["Duration"] {
                DetailBadge(icon: "clock.fill", label: "Duration", value: duration, color: .pink)
            }
        }
    }
}

struct OtherActivityDetails: View {
    let data: [String: String]
    
    var body: some View {
        if let activity = data["Activity"] {
            HStack {
                Image(systemName: "text.alignleft")
                    .foregroundColor(.gray)
                    .font(.qCaption)
                Text(activity)
                    .font(.qSubheadline)
                    .foregroundColor(.primary)
                Spacer()
            }
        }
    }
}

// MARK: - Detail Badge Component

struct DetailBadge: View {
    let icon: String
    let label: String
    let value: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.15))
                    .frame(width: 32, height: 32)
                
                Image(systemName: icon)
                    .font(.qCaption)
                    .foregroundColor(color)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.qCaption2)
                    .foregroundColor(.secondary)
                
                Text(value)
                    .font(.qSubheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
            }
            
            Spacer()
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(color.opacity(0.08))
        )
    }
}

// MARK: - Activities Calendar View

struct ActivitiesCalendarView: View {
    let activities: [ActivityLog]
    let pet: PetProfile
    let showAllDogs: Bool
    let pets: [PetProfile]
    let onEdit: ((ActivityLog) -> Void)?
    let onDelete: ((ActivityLog) -> Void)?
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var selectedDate = Date()
    @State private var householdMembers: [HumanProfile] = []
    
    // Helper to get pet name from ID
    func petName(for petId: String) -> String? {
        pets.first(where: { $0.id == petId })?.name
    }
    
    var activitiesForSelectedDate: [ActivityLog] {
        let calendar = Calendar.current
        return activities.filter { calendar.isDate($0.timestamp, inSameDayAs: selectedDate) }
            .sorted(by: { $0.timestamp > $1.timestamp })
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Compact Calendar Header
            CompactCalendarView(
                selectedDate: $selectedDate,
                activities: activities
            )
            .padding(.horizontal)
            .padding(.vertical, 12)
            .background(DarentsDesign.Colors.card)
            
            Divider()
            
            // Selected Date Header
            HStack {
                Text(selectedDate, format: .dateTime.month().day().year())
                    .font(.qHeadline)
                
                Spacer()
                
                if !activitiesForSelectedDate.isEmpty {
                    Text("\(activitiesForSelectedDate.count) \(activitiesForSelectedDate.count == 1 ? "activity" : "activities")")
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(DarentsDesign.Colors.honeyTint)
                        .cornerRadius(12)
                }
            }
            .padding()
            .background(DarentsDesign.Colors.card)
            
            // Activities for selected date
            if activitiesForSelectedDate.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "calendar.badge.clock")
                        .font(.quicksand(40))
                        .foregroundColor(.secondary)
                    
                    Text("No activities on this date")
                        .font(.qSubheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(activitiesForSelectedDate) { activity in
                            EnhancedActivityCard(
                                activity: activity,
                                pet: pet,
                                petName: showAllDogs ? petName(for: activity.petId) : nil,
                                performedByName: memberName(for: activity.performedByUserId),
                                onEdit: onEdit,
                                onDelete: onDelete
                            )
                            .padding(.horizontal)
                        }
                    }
                    .padding(.vertical)
                }
            }
        }
        .onAppear {
            print("📅 ActivitiesCalendarView appeared")
            print("   - Received \(activities.count) activities to display")
            print("   - Selected date: \(selectedDate)")
            print("   - Activities for selected date: \(activitiesForSelectedDate.count)")
            loadHouseholdMembers()
        }
        .onChange(of: selectedDate) { newDate in
            print("📅 Date changed to: \(newDate)")
            print("   - Activities on this date: \(activitiesForSelectedDate.count)")
        }
    }
    
    private func loadHouseholdMembers() {
        guard let userId = firebaseManager.currentUserId else { return }
        
        firebaseManager.fetchUserData(userId: userId) { userProfile, _, _ in
            guard let primaryHouseholdId = userProfile?.primaryHouseholdId else { return }
            
            firebaseManager.fetchHouseholdMembers(householdId: primaryHouseholdId) { result in
                if case .success(let members) = result {
                    DispatchQueue.main.async {
                        self.householdMembers = members
                    }
                }
            }
        }
    }
    
    private func memberName(for userId: String?) -> String? {
        guard let userId = userId else { return nil }
        return householdMembers.first(where: { $0.userId == userId })?.name
    }
}

// MARK: - Compact Calendar View

struct CompactCalendarView: View {
    @Binding var selectedDate: Date
    let activities: [ActivityLog]
    
    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
    
    @State private var currentMonth = Date()
    
    var currentMonthDays: [Date?] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: currentMonth),
              let monthFirstWeek = calendar.dateInterval(of: .weekOfMonth, for: monthInterval.start) else {
            return []
        }
        
        var dates: [Date?] = []
        var date = monthFirstWeek.start
        
        while date <= monthInterval.end {
            if calendar.isDate(date, equalTo: monthInterval.start, toGranularity: .month) {
                dates.append(date)
            } else {
                dates.append(nil)
            }
            date = calendar.date(byAdding: .day, value: 1, to: date)!
        }
        
        return dates
    }
    
    var body: some View {
        VStack(spacing: 8) {
            // Compact Month Header
            HStack {
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        currentMonth = calendar.date(byAdding: .month, value: -1, to: currentMonth) ?? currentMonth
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.qBody)
                        .foregroundColor(.primary)
                        .frame(width: 32, height: 32)
                        .background(DarentsDesign.Colors.cream)
                        .clipShape(Circle())
                }
                
                Spacer()
                
                Text(currentMonth, format: .dateTime.month(.wide).year())
                    .font(.qSubheadline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        currentMonth = calendar.date(byAdding: .month, value: 1, to: currentMonth) ?? currentMonth
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.qBody)
                        .foregroundColor(.primary)
                        .frame(width: 32, height: 32)
                        .background(DarentsDesign.Colors.cream)
                        .clipShape(Circle())
                }
            }
            
            // Day Headers - Compact
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(["S", "M", "T", "W", "T", "F", "S"], id: \.self) { day in
                    Text(day)
                        .font(.qCaption2)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .frame(height: 20)
                }
            }
            
            // Days Grid - Compact
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(currentMonthDays.indices, id: \.self) { index in
                    if let date = currentMonthDays[index] {
                        CompactCalendarDayCell(
                            date: date,
                            isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                            isToday: calendar.isDateInToday(date),
                            hasActivities: activities.contains(where: { calendar.isDate($0.timestamp, inSameDayAs: date) })
                        )
                        .onTapGesture {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                selectedDate = date
                            }
                        }
                    } else {
                        Color.clear
                            .frame(height: 32)
                    }
                }
            }
        }
        .onAppear {
            currentMonth = selectedDate
        }
    }
}

// MARK: - Compact Calendar Day Cell

struct CompactCalendarDayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let hasActivities: Bool
    
    var body: some View {
        ZStack {
            if isSelected {
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        LinearGradient(
                            colors: [DarentsDesign.Colors.brand, DarentsDesign.Colors.sage],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            } else if isToday {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.accentColor, lineWidth: 1.5)
            }
            
            VStack(spacing: 1) {
                Text("\(Calendar.current.component(.day, from: date))")
                    .font(.system(size: 13, weight: isSelected || isToday ? .semibold : .regular, design: .rounded))
                    .foregroundColor(isSelected ? .white : .primary)
                
                if hasActivities && !isSelected {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 3, height: 3)
                } else if hasActivities && isSelected {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 3, height: 3)
                } else {
                    // Placeholder to maintain height
                    Circle()
                        .fill(Color.clear)
                        .frame(width: 3, height: 3)
                }
            }
        }
        .frame(height: 32)
    }
}

// MARK: - Activity Form View

struct ActivityFormView: View {
    @Environment(\.dismiss) var dismiss
    let pet: PetProfile
    let activityType: ActivityType
    let onSave: (ActivityType, String, Date) -> Void
    
    @State private var notes = ""
    @State private var specificFields: [String: String] = [:]
    @State private var activityDate = Date()
    @State private var showDatePicker = false
    
    var body: some View {
        NavigationView {
            ZStack {
                LinearGradient(
                    colors: [DarentsDesign.Colors.card, activityType.color.opacity(0.05)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        // Header
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [activityType.color, activityType.color.opacity(0.7)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 80, height: 80)
                                
                                Image(systemName: activityType.icon)
                                    .font(.quicksand(40))
                                    .foregroundColor(.white)
                            }
                            
                            Text("Log \(activityType.rawValue)")
                                .font(.qTitle2)
                                .fontWeight(.bold)
                            
                            Text("for \(pet.name)")
                                .font(.qSubheadline)
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 20)
                        
                        // Date & Time Section
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Date & Time")
                                .font(.qHeadline)
                                .padding(.horizontal)
                            
                            Button {
                                showDatePicker.toggle()
                            } label: {
                                HStack {
                                    Image(systemName: "calendar.circle.fill")
                                        .font(.qTitle2)
                                        .foregroundColor(activityType.color)
                                    
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Date & Time")
                                            .font(.qSubheadline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.secondary)
                                        
                                        Text(activityDate, format: .dateTime.month().day().year().hour().minute())
                                            .font(.qBody)
                                            .foregroundColor(.primary)
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                }
                                .padding()
                                .background(DarentsDesign.Colors.card)
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color(.systemGray4), lineWidth: 1)
                                )
                            }
                            .padding(.horizontal)
                            
                            if showDatePicker {
                                VStack(alignment: .leading, spacing: 8) {
                                    DatePicker(
                                        "Select Date & Time",
                                        selection: $activityDate,
                                        displayedComponents: [.date, .hourAndMinute]
                                    )
                                    .datePickerStyle(.graphical)
                                    .padding()
                                    .background(DarentsDesign.Colors.card)
                                    .cornerRadius(12)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color(.systemGray4), lineWidth: 1)
                                    )
                                    
                                    Button {
                                        activityDate = Date()
                                    } label: {
                                        Label("Use Current Time", systemImage: "clock.fill")
                                            .font(.qSubheadline)
                                            .foregroundColor(.accentColor)
                                    }
                                    .padding(.horizontal, 4)
                                }
                                .padding(.horizontal)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: showDatePicker)
                        
                        // Type-specific fields
                        VStack(spacing: 16) {
                            ForEach(activityType.formFields, id: \.label) { field in
                                FormFieldView(
                                    field: field,
                                    value: Binding(
                                        get: { specificFields[field.label] ?? "" },
                                        set: { specificFields[field.label] = $0 }
                                    )
                                )
                            }
                        }
                        .padding(.horizontal)
                        
                        // Notes
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Additional Notes")
                                .font(.qSubheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.secondary)
                            
                            TextEditor(text: $notes)
                                .frame(height: 100)
                                .padding(8)
                                .background(DarentsDesign.Colors.card)
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color(.systemGray4), lineWidth: 1)
                                )
                        }
                        .padding(.horizontal)
                        
                        // Save Button
                        Button {
                            saveActivity()
                        } label: {
                            Label("Save Activity", systemImage: "checkmark.circle.fill")
                                .font(.qHeadline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(
                                    LinearGradient(
                                        colors: [activityType.color, activityType.color.opacity(0.8)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(16)
                                .shadow(color: activityType.color.opacity(0.3), radius: 8, x: 0, y: 4)
                        }
                        .padding(.horizontal)
                        .padding(.top, 8)
                    }
                    .padding(.vertical)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func saveActivity() {
        var formattedNotes = ""
        
        // Add specific fields to notes
        for field in activityType.formFields {
            if let value = specificFields[field.label], !value.isEmpty {
                if !formattedNotes.isEmpty {
                    formattedNotes += "\n"
                }
                formattedNotes += "\(field.label): \(value)"
            }
        }
        
        // Add additional notes
        if !notes.isEmpty {
            if !formattedNotes.isEmpty {
                formattedNotes += "\n\n"
            }
            formattedNotes += "Notes: \(notes)"
        }
        
        onSave(activityType, formattedNotes, activityDate)
        dismiss()
    }
}

// MARK: - Form Field View

struct FormFieldView: View {
    let field: ActivityFormField
    @Binding var value: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(field.label)
                .font(.qSubheadline)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
            
            if field.isMultiline {
                TextEditor(text: $value)
                    .frame(height: 80)
                    .padding(8)
                    .background(DarentsDesign.Colors.card)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color(.systemGray4), lineWidth: 1)
                    )
            } else {
                TextField(field.placeholder, text: $value)
                    .textFieldStyle(.plain)
                    .padding()
                    .background(DarentsDesign.Colors.card)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color(.systemGray4), lineWidth: 1)
                    )
            }
        }
    }
}

// MARK: - Form Field Model

struct ActivityFormField {
    let label: String
    let placeholder: String
    let isMultiline: Bool
    
    init(_ label: String, placeholder: String, isMultiline: Bool = false) {
        self.label = label
        self.placeholder = placeholder
        self.isMultiline = isMultiline
    }
}

// MARK: - Edit Activity Form View

struct EditActivityFormView: View {
    @Environment(\.dismiss) var dismiss
    let activity: ActivityLog
    let pet: PetProfile
    let onSave: (ActivityType, String, Date) -> Void
    
    @State private var selectedType: ActivityType
    @State private var notes: String
    @State private var activityDate: Date
    @State private var showDatePicker = false
    
    init(activity: ActivityLog, pet: PetProfile, onSave: @escaping (ActivityType, String, Date) -> Void) {
        self.activity = activity
        self.pet = pet
        self.onSave = onSave
        _selectedType = State(initialValue: activity.type)
        _notes = State(initialValue: activity.notes)
        _activityDate = State(initialValue: activity.timestamp)
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                LinearGradient(
                    colors: [DarentsDesign.Colors.card, selectedType.color.opacity(0.05)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        // Header
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [selectedType.color, selectedType.color.opacity(0.7)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 80, height: 80)
                                
                                Image(systemName: selectedType.icon)
                                    .font(.quicksand(40))
                                    .foregroundColor(.white)
                            }
                            
                            Text("Edit Activity")
                                .font(.qTitle2)
                                .fontWeight(.bold)
                            
                            Text("for \(pet.name)")
                                .font(.qSubheadline)
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 20)
                        
                        // Activity Type Picker
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Activity Type")
                                .font(.qHeadline)
                                .padding(.horizontal)
                            
                            Picker("Activity Type", selection: $selectedType) {
                                ForEach(ActivityType.allCases) { type in
                                    Label(type.rawValue, systemImage: type.icon)
                                        .tag(type)
                                }
                            }
                            .pickerStyle(.menu)
                            .padding()
                            .background(DarentsDesign.Colors.card)
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color(.systemGray4), lineWidth: 1)
                            )
                            .padding(.horizontal)
                        }
                        
                        // Date & Time Section
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Date & Time")
                                .font(.qHeadline)
                                .padding(.horizontal)
                            
                            Button {
                                showDatePicker.toggle()
                            } label: {
                                HStack {
                                    Image(systemName: "calendar.circle.fill")
                                        .font(.qTitle2)
                                        .foregroundColor(selectedType.color)
                                    
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Date & Time")
                                            .font(.qSubheadline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.secondary)
                                        
                                        Text(activityDate, format: .dateTime.month().day().year().hour().minute())
                                            .font(.qBody)
                                            .foregroundColor(.primary)
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                }
                                .padding()
                                .background(DarentsDesign.Colors.card)
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color(.systemGray4), lineWidth: 1)
                                )
                            }
                            .padding(.horizontal)
                            
                            if showDatePicker {
                                VStack(alignment: .leading, spacing: 8) {
                                    DatePicker(
                                        "Select Date & Time",
                                        selection: $activityDate,
                                        displayedComponents: [.date, .hourAndMinute]
                                    )
                                    .datePickerStyle(.graphical)
                                    .padding()
                                    .background(DarentsDesign.Colors.card)
                                    .cornerRadius(12)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color(.systemGray4), lineWidth: 1)
                                    )
                                    
                                    Button {
                                        activityDate = Date()
                                    } label: {
                                        Label("Use Current Time", systemImage: "clock.fill")
                                            .font(.qSubheadline)
                                            .foregroundColor(.accentColor)
                                    }
                                    .padding(.horizontal, 4)
                                }
                                .padding(.horizontal)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: showDatePicker)
                        
                        // Notes
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Notes")
                                .font(.qHeadline)
                                .padding(.horizontal)
                            
                            TextEditor(text: $notes)
                                .frame(height: 120)
                                .padding(8)
                                .background(DarentsDesign.Colors.card)
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color(.systemGray4), lineWidth: 1)
                                )
                                .padding(.horizontal)
                        }
                        
                        // Save Button
                        Button {
                            saveActivity()
                        } label: {
                            Label("Save Changes", systemImage: "checkmark.circle.fill")
                                .font(.qHeadline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(
                                    LinearGradient(
                                        colors: [selectedType.color, selectedType.color.opacity(0.8)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(16)
                                .shadow(color: selectedType.color.opacity(0.3), radius: 8, x: 0, y: 4)
                        }
                        .padding(.horizontal)
                        .padding(.top, 8)
                    }
                    .padding(.vertical)
                }
            }
            .navigationTitle("Edit Activity")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func saveActivity() {
        onSave(selectedType, notes, activityDate)
        dismiss()
    }
}

// MARK: - Activity Type Extensions

extension ActivityType {
    var icon: String {
        switch self {
        case .walk: return "figure.walk"
        case .food: return "fork.knife.circle.fill"
        case .medication: return "cross.case.fill"
        case .vet: return "cross.circle.fill"
        case .grooming: return "scissors"
        case .play: return "tennisball.fill"
        case .other: return "ellipsis.circle.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .walk: return DarentsDesign.Colors.sage
        case .food: return DarentsDesign.Colors.brand
        case .medication: return DarentsDesign.Colors.coral
        case .vet: return DarentsDesign.Colors.plum
        case .grooming: return DarentsDesign.Colors.dustyBlue
        case .play: return DarentsDesign.Colors.rosy
        case .other: return DarentsDesign.Colors.taupe
        }
    }
    
    var formFields: [ActivityFormField] {
        switch self {
        case .food:
            return [
                ActivityFormField("Food Type", placeholder: "e.g., Dry kibble, Wet food"),
                ActivityFormField("Amount", placeholder: "e.g., 1 cup, 2 cans")
            ]
        case .medication:
            return [
                ActivityFormField("Medication Name", placeholder: "e.g., Heartworm prevention"),
                ActivityFormField("Dosage", placeholder: "e.g., 1 tablet, 5ml"),
                ActivityFormField("Administered By", placeholder: "Your name")
            ]
        case .walk:
            return [
                ActivityFormField("Duration", placeholder: "e.g., 30 minutes"),
                ActivityFormField("Distance", placeholder: "e.g., 2 miles")
            ]
        case .vet:
            return [
                ActivityFormField("Veterinarian", placeholder: "Dr. Smith"),
                ActivityFormField("Reason", placeholder: "Annual checkup"),
                ActivityFormField("Next Visit", placeholder: "Date or notes")
            ]
        case .grooming:
            return [
                ActivityFormField("Service", placeholder: "Bath, nail trim, haircut"),
                ActivityFormField("Groomer", placeholder: "Name or location")
            ]
        case .play:
            return [
                ActivityFormField("Activity", placeholder: "e.g., Fetch, tug-of-war"),
                ActivityFormField("Duration", placeholder: "e.g., 20 minutes")
            ]
        case .other:
            return [
                ActivityFormField("Activity", placeholder: "What happened?", isMultiline: true)
            ]
        }
    }
}

// MARK: - Preview

#Preview {
    TrackingView()
}
