//
//  ContentView.swift
//  DarentsApp
//
//  Created by Tia Burton on 1/10/26.
//

import SwiftUI
import AuthenticationServices
import FirebaseAuth
import CoreText

// MARK: - Modern Design System

struct DarentsDesign {
    
    // MARK: - Brand Colors (Adaptive to Light/Dark Mode)
    
    struct Colors {
        // MARK: Warm Minimal palette — muted honey + cream/charcoal, adaptive light/dark.
        // Honey is used SPARINGLY (accents, active states, the single primary CTA), never large fills.
        static let brand          = Color(lightHex: 0xCE9A5C, darkHex: 0xB98A52) // muted toasted honey
        static let brandSecondary = Color(lightHex: 0x7E9A84, darkHex: 0x9BB79F) // sage
        static let cream          = Color(lightHex: 0xF7F1E8, darkHex: 0x1E1A17) // warm canvas / screen bg
        static let card           = Color(lightHex: 0xFFFFFF, darkHex: 0x2A2420) // surface
        static let cocoa          = Color(lightHex: 0x3A302B, darkHex: 0xEDE3D6) // primary text
        static let honeyTint      = Color(lightHex: 0xF1E7D6, darkHex: 0x3A322A) // pale wash for tinted chips/avatars

        // Harmonized secondary accents (low-chroma, warm-leaning)
        static let sage      = Color(lightHex: 0x7E9A84, darkHex: 0x9BB79F)
        static let coral     = Color(lightHex: 0xDD8168, darkHex: 0xE59A85)
        static let plum      = Color(lightHex: 0x9E8AA6, darkHex: 0xB6A3BE)
        static let dustyBlue = Color(lightHex: 0x7FA0B0, darkHex: 0x9BBCCB)
        static let rosy      = Color(lightHex: 0xD98BA0, darkHex: 0xE0A2B3)
        static let taupe     = Color(lightHex: 0xB3A89E, darkHex: 0x9C9186)

        // Semantic Colors
        static let accent      = brand
        static let destructive = Color(lightHex: 0xC1584A, darkHex: 0xE08574) // warm red
        static let success     = sage
        static let warning     = brand

        // UI Colors — warm-tinted, adaptive
        static let background          = cream
        static let secondaryBackground = card
        static let tertiaryBackground  = honeyTint
        static let groupedBackground   = cream

        // Text Colors — warm, adaptive
        static let label          = cocoa
        static let secondaryLabel  = Color(lightHex: 0x948A80, darkHex: 0xA99E92)
        static let tertiaryLabel   = Color(lightHex: 0xB3A89E, darkHex: 0x877E72)
        static let quaternaryLabel = Color(.quaternaryLabel)

        // Separator Colors (kept subtle/system)
        static let separator = Color(.separator)
        static let opaqueSeparator = Color(.opaqueSeparator)

        // Fill Colors for Components (kept subtle/system)
        static let fill = Color(.systemFill)
        static let secondaryFill = Color(.secondarySystemFill)
        static let tertiaryFill = Color(.tertiarySystemFill)
        static let quaternaryFill = Color(.quaternarySystemFill)
    }
    
    // MARK: - Gradients
    
    struct Gradients {
        // Near-flat honey wash — the ONLY brand gradient, used sparingly (logo tile / primary CTA).
        static let brand = LinearGradient(
            colors: [Colors.brand, Colors.brand.opacity(0.82)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        // Barely-there warm surface gradient for large backgrounds.
        static let subtle = LinearGradient(
            colors: [Colors.card, Colors.cream],
            startPoint: .top,
            endPoint: .bottom
        )
    }
    
    // MARK: - Typography (SF Pro System Font)
    
    struct Typography {
        // Display — Quicksand (rounded brand typeface)
        static let largeTitle = Font.qLargeTitle
        static let title = Font.qTitle
        static let title2 = Font.qTitle2
        static let title3 = Font.qTitle3

        // Body
        static let headline = Font.qHeadline
        static let body = Font.qBody
        static let bodyMedium = Font.qBodyMedium
        static let bodySemibold = Font.qBodySemibold
        static let callout = Font.qCallout

        // Small
        static let subheadline = Font.qSubheadline
        static let footnote = Font.qFootnote
        static let caption = Font.qCaption
        static let caption2 = Font.qCaption2
    }
    
    // MARK: - Spacing
    
    struct Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 24
        static let xxxl: CGFloat = 32
    }
    
    // MARK: - Corner Radius
    
    struct CornerRadius {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 24
        static let full: CGFloat = 999
    }
    
    // MARK: - Animations
    
    struct Animations {
        static let spring = Animation.spring(response: 0.3, dampingFraction: 0.75)
        static let smooth = Animation.easeInOut(duration: 0.25)
        static let quick = Animation.easeInOut(duration: 0.15)
        static let subtle = Animation.easeInOut(duration: 0.2)
    }
    
    // MARK: - Shadows
    
    struct Shadows {
        static let sm = Shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        static let md = Shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 2)
        static let lg = Shadow(color: .black.opacity(0.15), radius: 16, x: 0, y: 4)
    }
    
    struct Shadow {
        let color: Color
        let radius: CGFloat
        let x: CGFloat
        let y: CGFloat
    }
}

// MARK: - Color Extension for Default Values

extension Color {
    init(_ name: String, defaultColor: Color) {
        if let uiColor = UIColor(named: name) {
            self.init(uiColor: uiColor)
        } else {
            self = defaultColor
        }
    }
}

// MARK: - Reusable Components

struct DarentsButton: View {
    enum Style {
        case primary
        case secondary
        case outline
        case destructive
    }
    
    let title: String
    let icon: String?
    let style: Style
    let action: () -> Void
    
    init(
        _ title: String,
        icon: String? = nil,
        style: Style = .primary,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.style = style
        self.action = action
    }
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: DarentsDesign.Spacing.sm) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(DarentsDesign.Typography.headline)
                }
                Text(title)
                    .font(DarentsDesign.Typography.bodySemibold)
            }
            .foregroundColor(foregroundColor)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(backgroundColor)
            .cornerRadius(DarentsDesign.CornerRadius.md)
            .overlay(
                RoundedRectangle(cornerRadius: DarentsDesign.CornerRadius.md)
                    .stroke(borderColor, lineWidth: style == .outline ? 1.5 : 0)
            )
        }
    }
    
    private var foregroundColor: Color {
        switch style {
        case .primary: return .white
        case .secondary: return DarentsDesign.Colors.label
        case .outline: return DarentsDesign.Colors.brand
        case .destructive: return .white
        }
    }
    
    private var backgroundColor: Color {
        switch style {
        case .primary: return DarentsDesign.Colors.brand
        case .secondary: return DarentsDesign.Colors.secondaryBackground
        case .outline: return .clear
        case .destructive: return DarentsDesign.Colors.destructive
        }
    }
    
    private var borderColor: Color {
        style == .outline ? DarentsDesign.Colors.brand : .clear
    }
}

struct ContentView: View {
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    var body: some View {
        if firebaseManager.isAuthenticated {
            // User is signed in - show the main app
            MainTabView()
                .onAppear {
                    // Verify auth state is still valid
                    firebaseManager.forceAuthStateRefresh()
                }
        } else {
            // User is not signed in - show login
            AuthenticationView()
        }
    }
}

// MARK: - Main Tab View

struct MainTabView: View {
    var body: some View {
        TabView {
            TrackingView()
                .tabItem {
                    Label("Track", systemImage: "list.clipboard.fill")
                }
            
            PetsManagementView()
                .tabItem {
                    Label("Dogs", systemImage: "dog.fill")
                }
            
            PostComposerView()
                .tabItem {
                    Label("Post", systemImage: "plus.app")
                }
            
            SocialFeedView()
                .tabItem {
                    Label("Feed", systemImage: "photo.on.rectangle.angled")
                }
            
            ProfileManagementView()
                .tabItem {
                    Label("Profile", systemImage: "person.fill")
                }
        }
    }
}

// MARK: - Authentication View

struct AuthenticationView: View {
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var email = ""
    @State private var password = ""
    @State private var isSignUp = false
    @State private var showingForgotPassword = false
    @State private var showingResetAlert = false
    @State private var resetAlertMessage = ""
    @State private var appleSignInDelegate = AppleSignInDelegate()
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: DarentsDesign.Spacing.xxxl) {
                    // Header
                    VStack(spacing: DarentsDesign.Spacing.lg) {
                        // App Icon
                        ZStack {
                            RoundedRectangle(cornerRadius: 22)
                                .fill(DarentsDesign.Gradients.brand)
                                .frame(width: 80, height: 80)
                            
                            Image(systemName: "dog.fill")
                                .font(.quicksand(40, .semibold))
                                .foregroundColor(.white)
                        }
                        .padding(.top, DarentsDesign.Spacing.xxxl)
                        
                        VStack(spacing: DarentsDesign.Spacing.sm) {
                            Text("Welcome to Darents")
                                .font(DarentsDesign.Typography.largeTitle)
                                .foregroundColor(DarentsDesign.Colors.label)
                            
                            Text("For dog parents who care")
                                .font(DarentsDesign.Typography.subheadline)
                                .foregroundColor(DarentsDesign.Colors.secondaryLabel)
                        }
                    }
                    
                    VStack(spacing: DarentsDesign.Spacing.lg) {
                        // Social Sign-In Buttons
                        VStack(spacing: DarentsDesign.Spacing.md) {
                            // Apple Sign-In Button
                            SignInWithAppleButton(
                                onRequest: { request in
                                    request.requestedScopes = [.fullName, .email]
                                    let nonce = firebaseManager.randomNonceString()
                                    request.nonce = firebaseManager.sha256(nonce)
                                    appleSignInDelegate.setNonce(nonce)
                                },
                                onCompletion: { result in
                                    handleAppleSignIn(result)
                                }
                            )
                            .signInWithAppleButtonStyle(.black)
                            .frame(height: 52)
                            .cornerRadius(DarentsDesign.CornerRadius.md)
                            
                            // Google Sign-In Button
                            Button(action: handleGoogleSignIn) {
                                HStack(spacing: DarentsDesign.Spacing.md) {
                                    Image(systemName: "globe")
                                        .font(.quicksand(18, .medium))
                                    
                                    Text("Continue with Google")
                                        .font(DarentsDesign.Typography.bodySemibold)
                                }
                                .foregroundColor(DarentsDesign.Colors.label)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(DarentsDesign.Colors.secondaryBackground)
                                .cornerRadius(DarentsDesign.CornerRadius.md)
                            }
                        }
                        
                        // Divider
                        HStack(spacing: DarentsDesign.Spacing.md) {
                            Rectangle()
                                .fill(DarentsDesign.Colors.separator)
                                .frame(height: 1)
                            
                            Text("or")
                                .font(DarentsDesign.Typography.footnote)
                                .foregroundColor(DarentsDesign.Colors.tertiaryLabel)
                            
                            Rectangle()
                                .fill(DarentsDesign.Colors.separator)
                                .frame(height: 1)
                        }
                        
                        // Email and Password Fields
                        VStack(spacing: DarentsDesign.Spacing.md) {
                            TextField("Email", text: $email)
                                .textContentType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .keyboardType(.emailAddress)
                                .autocorrectionDisabled()
                                .padding(DarentsDesign.Spacing.lg)
                                .background(DarentsDesign.Colors.secondaryBackground)
                                .cornerRadius(DarentsDesign.CornerRadius.md)
                            
                            SecureField("Password", text: $password)
                                .textContentType(isSignUp ? .newPassword : .password)
                                .padding(DarentsDesign.Spacing.lg)
                                .background(DarentsDesign.Colors.secondaryBackground)
                                .cornerRadius(DarentsDesign.CornerRadius.md)
                        }
                        
                        // Forgot Password Link (only show when signing in)
                        if !isSignUp {
                            HStack {
                                Spacer()
                                Button("Forgot Password?") {
                                    showingForgotPassword = true
                                }
                                .font(DarentsDesign.Typography.footnote)
                                .foregroundColor(DarentsDesign.Colors.brand)
                            }
                        }
                        
                        // Error Message
                        if let errorMessage = firebaseManager.errorMessage {
                            HStack(spacing: DarentsDesign.Spacing.sm) {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .font(.qCaption)
                                Text(errorMessage)
                                    .font(DarentsDesign.Typography.caption)
                                    .multilineTextAlignment(.leading)
                            }
                            .foregroundColor(DarentsDesign.Colors.destructive)
                            .padding(DarentsDesign.Spacing.md)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(DarentsDesign.Colors.destructive.opacity(0.1))
                            .cornerRadius(DarentsDesign.CornerRadius.sm)
                        }
                        
                        // Sign In/Sign Up Button
                        DarentsButton(
                            isSignUp ? "Create Account" : "Sign In",
                            icon: nil,
                            style: .primary
                        ) {
                            if isSignUp {
                                firebaseManager.signUp(email: email, password: password)
                            } else {
                                firebaseManager.signIn(email: email, password: password)
                            }
                        }
                        .disabled(email.isEmpty || password.isEmpty)
                        .opacity(email.isEmpty || password.isEmpty ? 0.5 : 1.0)
                        
                        // Toggle Sign In/Sign Up
                        Button(action: {
                            withAnimation(DarentsDesign.Animations.spring) {
                                isSignUp.toggle()
                            }
                        }) {
                            HStack(spacing: 4) {
                                Text(isSignUp ? "Already have an account?" : "Don't have an account?")
                                    .foregroundColor(DarentsDesign.Colors.secondaryLabel)
                                Text(isSignUp ? "Sign In" : "Sign Up")
                                    .foregroundColor(DarentsDesign.Colors.brand)
                                    .fontWeight(.semibold)
                            }
                            .font(DarentsDesign.Typography.subheadline)
                        }
                    }
                    .padding(.horizontal, DarentsDesign.Spacing.xl)
                }
                .padding(.bottom, DarentsDesign.Spacing.xxxl)
            }
            .background(DarentsDesign.Colors.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .sheet(isPresented: $showingForgotPassword) {
                ForgotPasswordView(onPasswordResetSent: { message in
                    resetAlertMessage = message
                    showingResetAlert = true
                })
            }
            .alert("Password Reset", isPresented: $showingResetAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(resetAlertMessage)
            }
        }
    }
    
    // MARK: - Google Sign-In Handler
    
    private func handleGoogleSignIn() {
        // Get the root view controller
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootViewController = windowScene.windows.first?.rootViewController else {
            print("❌ Could not find root view controller")
            return
        }
        
        // Find the topmost presented view controller
        var topController = rootViewController
        while let presented = topController.presentedViewController {
            topController = presented
        }
        
        print("🔐 Starting Google Sign-In...")
        firebaseManager.signInWithGoogle(presenting: topController) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let user):
                    print("✅ Google Sign-In successful: \(user.email ?? "no email")")
                    // Auth state listener will handle navigation
                case .failure(let error):
                    print("❌ Google Sign-In failed: \(error.localizedDescription)")
                    firebaseManager.errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    // MARK: - Apple Sign-In Handler
    
    private func handleAppleSignIn(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let authorization):
            guard let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential else {
                firebaseManager.errorMessage = "Invalid Apple credential"
                return
            }
            
            guard let nonce = appleSignInDelegate.currentNonce else {
                firebaseManager.errorMessage = "Invalid authentication state"
                return
            }
            
            guard let appleIDToken = appleIDCredential.identityToken,
                  let idTokenString = String(data: appleIDToken, encoding: .utf8) else {
                firebaseManager.errorMessage = "Unable to serialize token string from data"
                return
            }
            
            // Create Firebase credential
            let credential = OAuthProvider.credential(
                withProviderID: "apple.com",
                idToken: idTokenString,
                rawNonce: nonce
            )
            
            // Sign in with Firebase
            Auth.auth().signIn(with: credential) { authResult, error in
                DispatchQueue.main.async {
                    if let error = error {
                        print("❌ Apple Sign-In failed: \(error.localizedDescription)")
                        firebaseManager.errorMessage = error.localizedDescription
                    } else if let user = authResult?.user {
                        print("✅ Apple Sign-In successful: \(user.email ?? "no email")")
                        // Auth state listener will handle navigation
                    }
                }
            }
            
        case .failure(let error):
            print("❌ Apple Sign-In authorization failed: \(error.localizedDescription)")
            // Don't show error for user cancellation
            if (error as NSError).code != ASAuthorizationError.canceled.rawValue {
                firebaseManager.errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Pets View (Placeholder)

struct PetsView: View {
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var pets: [PetProfile] = []
    @State private var showingAddPet = false
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var isLoading = false
    
    var body: some View {
        NavigationView {
            Group {
                if isLoading {
                    ProgressView("Loading pets...")
                } else {
                    List {
                        if pets.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "pawprint")
                                    .font(.quicksand(60))
                                    .foregroundColor(.gray)
                                Text("No pets yet")
                                    .font(.qHeadline)
                                Text("Add your first pet to get started")
                                    .font(.qSubheadline)
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 60)
                        } else {
                            ForEach(pets) { pet in
                                PetRowView(pet: pet)
                            }
                        }
                    }
                }
            }
            .navigationTitle("My Pets")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingAddPet = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddPet) {
                AddPetView(onSave: { newPet in
                    // Save new pet
                    saveNewPet(newPet)
                })
            }
            .alert("Pet Status", isPresented: $showingAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(alertMessage)
            }
            .onAppear(perform: loadPets)
        }
    }
    
    private func loadPets() {
        guard let userId = firebaseManager.currentUserId else { return }
        
        isLoading = true
        firebaseManager.fetchUserData(userId: userId) { userProfile, petProfiles, error in
            DispatchQueue.main.async {
                isLoading = false
                
                if let error = error {
                    print("Error loading pets: \(error.localizedDescription)")
                    // Even if there's an error, show empty state
                    self.pets = []
                } else if let petProfiles = petProfiles {
                    self.pets = petProfiles
                } else {
                    self.pets = []
                }
            }
        }
    }
    
    private func saveNewPet(_ pet: PetProfile) {
        guard let userId = firebaseManager.currentUserId else {
            alertMessage = "Error: User not authenticated"
            showingAlert = true
            return
        }
        
        // Get user's email from Firebase Auth
        guard let userEmail = firebaseManager.currentUserEmail else {
            alertMessage = "Error: Could not get user email"
            showingAlert = true
            return
        }
        
        isLoading = true
        
        // Fetch current user profile and pets
        firebaseManager.fetchUserData(userId: userId) { userProfile, existingPets, error in
            var allPets = existingPets ?? []
            allPets.append(pet)
            
            // Use existing profile or create a new one with the user's email
            let profile: UserProfile
            if let existingProfile = userProfile {
                profile = existingProfile
            } else {
                // Create a new user profile
                profile = UserProfile(
                    id: userId,
                    email: userEmail,
                    displayName: userEmail.components(separatedBy: "@").first
                )
            }
            
            // Save the profile with all pets
            firebaseManager.saveUserData(userProfile: profile, petProfiles: allPets) { error in
                DispatchQueue.main.async {
                    isLoading = false
                    
                    if let error = error {
                        print("Error saving pet: \(error.localizedDescription)")
                        
                        // Check if it's a permission error
                        let errorString = error.localizedDescription.lowercased()
                        if errorString.contains("permission") || errorString.contains("denied") {
                            alertMessage = "Permission Error: Please update your Firestore security rules. Check the console for details."
                        } else {
                            alertMessage = "Failed to save pet: \(error.localizedDescription)"
                        }
                        showingAlert = true
                    } else {
                        alertMessage = "Pet '\(pet.name)' added successfully!"
                        showingAlert = true
                        loadPets()
                    }
                }
            }
        }
    }
}

// MARK: - Pet Row View

struct PetRowView: View {
    let pet: PetProfile
    
    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color.blue.opacity(0.2))
                .frame(width: 50, height: 50)
                .overlay(
                    Text(String(pet.name.prefix(1)))
                        .font(.qTitle3)
                        .fontWeight(.semibold)
                        .foregroundColor(DarentsDesign.Colors.brand)
                )
            
            VStack(alignment: .leading, spacing: 4) {
                Text(pet.name)
                    .font(.qHeadline)
                
                Text(pet.species)
                    .font(.qSubheadline)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Add Pet View

struct AddPetView: View {
    @Environment(\.dismiss) var dismiss
    let onSave: (PetProfile) -> Void
    
    @State private var name = ""
    @State private var species = "Dog"
    @State private var breed = ""
    
    let speciesOptions = ["Dog", "Cat", "Bird", "Rabbit", "Other"]
    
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
            }
            .navigationTitle("Add Pet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let newPet = PetProfile(
                            name: name,
                            species: species,
                            breed: breed.isEmpty ? nil : breed
                        )
                        onSave(newPet)
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}

// MARK: - Forgot Password View

struct ForgotPasswordView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var email = ""
    @State private var isLoading = false
    
    let onPasswordResetSent: (String) -> Void
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: DarentsDesign.Spacing.xxxl) {
                    VStack(spacing: DarentsDesign.Spacing.lg) {
                        // Icon
                        ZStack {
                            Circle()
                                .fill(DarentsDesign.Colors.brand.opacity(0.1))
                                .frame(width: 80, height: 80)
                            
                            Image(systemName: "lock.rotation")
                                .font(.quicksand(36, .medium))
                                .foregroundColor(DarentsDesign.Colors.brand)
                        }
                        .padding(.top, DarentsDesign.Spacing.xxxl)
                        
                        // Title and Description
                        VStack(spacing: DarentsDesign.Spacing.sm) {
                            Text("Reset Password")
                                .font(DarentsDesign.Typography.title2)
                                .foregroundColor(DarentsDesign.Colors.label)
                            
                            Text("Enter your email address and we'll send you a link to reset your password.")
                                .font(DarentsDesign.Typography.subheadline)
                                .foregroundColor(DarentsDesign.Colors.secondaryLabel)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }
                    }
                    
                    // Email Field
                    VStack(alignment: .leading, spacing: DarentsDesign.Spacing.sm) {
                        Text("Email")
                            .font(DarentsDesign.Typography.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(DarentsDesign.Colors.secondaryLabel)
                        
                        TextField("Enter your email", text: $email)
                            .textContentType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled()
                            .padding(DarentsDesign.Spacing.lg)
                            .background(DarentsDesign.Colors.secondaryBackground)
                            .cornerRadius(DarentsDesign.CornerRadius.md)
                    }
                    .padding(.horizontal, DarentsDesign.Spacing.xl)
                    
                    // Send Reset Link Button
                    VStack(spacing: DarentsDesign.Spacing.md) {
                        DarentsButton(
                            isLoading ? "Sending..." : "Send Reset Link",
                            icon: isLoading ? nil : "paperplane.fill",
                            style: .primary
                        ) {
                            sendPasswordReset()
                        }
                        .disabled(email.isEmpty || isLoading)
                        .opacity(email.isEmpty || isLoading ? 0.5 : 1.0)
                    }
                    .padding(.horizontal, DarentsDesign.Spacing.xl)
                    
                    Spacer()
                }
            }
            .background(DarentsDesign.Colors.background.ignoresSafeArea())
            .navigationTitle("Forgot Password")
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
    
    private func sendPasswordReset() {
        isLoading = true
        
        firebaseManager.sendPasswordReset(email: email) { result in
            isLoading = false
            
            switch result {
            case .success:
                onPasswordResetSent("Password reset email sent to \(email). Please check your inbox.")
                dismiss()
            case .failure(let error):
                onPasswordResetSent("Error: \(error.localizedDescription)")
                dismiss()
            }
        }
    }
}

// MARK: - Profile View (Placeholder)

struct ProfileView: View {
    @StateObject private var firebaseManager = FirebaseManager.shared
    
    var body: some View {
        NavigationView {
            List {
                Section {
                    if let userId = firebaseManager.currentUserId {
                        HStack {
                            Text("User ID")
                            Spacer()
                            Text(userId)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                }
                
                Section {
                    Button(role: .destructive, action: {
                        firebaseManager.signOut()
                    }) {
                        Text("Sign Out")
                    }
                }
            }
            .navigationTitle("Profile")
        }
    }
}

// MARK: - Preview

#Preview {
    ContentView()
}



// MARK: - Warm Minimal Theme Foundation

/// Quicksand typeface helpers. Custom fonts ignore `.fontWeight(...)`, so weight
/// is baked into the chosen face. All helpers scale with Dynamic Type via `relativeTo:`.
extension Font {
    static func quicksand(_ size: CGFloat, _ weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        Font.custom(DarentsFonts.name(for: weight), size: size, relativeTo: style)
    }

    static var qLargeTitle: Font   { quicksand(32, .bold,     relativeTo: .largeTitle) }
    static var qTitle: Font        { quicksand(27, .bold,     relativeTo: .title) }
    static var qTitle2: Font       { quicksand(22, .semibold, relativeTo: .title2) }
    static var qTitle3: Font       { quicksand(20, .semibold, relativeTo: .title3) }
    static var qHeadline: Font     { quicksand(17, .semibold, relativeTo: .headline) }
    static var qBody: Font         { quicksand(17, .regular,  relativeTo: .body) }
    static var qBodyMedium: Font   { quicksand(17, .medium,   relativeTo: .body) }
    static var qBodySemibold: Font { quicksand(17, .semibold, relativeTo: .body) }
    static var qCallout: Font      { quicksand(16, .medium,   relativeTo: .callout) }
    static var qSubheadline: Font  { quicksand(15, .medium,   relativeTo: .subheadline) }
    static var qFootnote: Font     { quicksand(13, .medium,   relativeTo: .footnote) }
    static var qCaption: Font      { quicksand(12, .medium,   relativeTo: .caption) }
    static var qCaption2: Font     { quicksand(11, .medium,   relativeTo: .caption2) }
}

enum DarentsFonts {
    static func name(for weight: Font.Weight) -> String {
        switch weight {
        case .black, .heavy, .bold: return "Quicksand-Bold"
        case .semibold:             return "Quicksand-SemiBold"
        case .medium:               return "Quicksand-Medium"
        default:                    return "Quicksand-Regular"
        }
    }

    /// Registers the bundled Quicksand TTFs at launch (fonts are not listed in UIAppFonts).
    static func registerAll() {
        for name in ["Quicksand-Regular", "Quicksand-Medium", "Quicksand-SemiBold", "Quicksand-Bold"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

// MARK: - Adaptive hex colors

extension Color {
    /// Adaptive color that resolves to `lightHex` in light mode and `darkHex` in dark mode.
    init(lightHex: UInt, darkHex: UInt) {
        self = Color(UIColor { traits in
            UIColor(darentsHex: traits.userInterfaceStyle == .dark ? darkHex : lightHex)
        })
    }
}

extension UIColor {
    convenience init(darentsHex hex: UInt, alpha: CGFloat = 1) {
        self.init(
            red:   CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue:  CGFloat(hex & 0xFF) / 255.0,
            alpha: alpha
        )
    }
}

// MARK: - Household Pet Count (single source of truth)

/// Displays a household's pet count read from the actual `pets` collection —
/// the same source the dog lists use — so the count can never drift from the
/// list (unlike the denormalized `household.petIds` array). Style it with the
/// usual `.font()` / `.foregroundColor()` modifiers at the call site.
struct HouseholdPetCountLabel: View {
    let householdId: String?
    var systemImage: String = "pawprint.fill"
    @State private var count: Int?

    var body: some View {
        Label("\(count ?? 0)", systemImage: systemImage)
            .redacted(reason: count == nil ? .placeholder : [])
            .onAppear(perform: load)
            .onChange(of: householdId) { _ in load() }
    }

    private func load() {
        guard let householdId else { return }
        FirebaseManager.shared.fetchHouseholdPetCount(householdId: householdId) { value in
            self.count = value
        }
    }
}
