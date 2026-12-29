import SwiftUI
import PhotosUI

struct PostComposerView: View {
    @StateObject private var firebaseManager = FirebaseManager.shared
    @State private var currentHousehold: Household?
    @State private var caption: String = ""
    @State private var audience: PostAudience = .household
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var isPosting: Bool = false
    @State private var showingSuccess: Bool = false
    @FocusState private var captionIsFocused: Bool
    
    var body: some View {
        NavigationView {
            ZStack {
                // Background
                DarentsDesign.Colors.cream
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 0) {
                        // Image Section
                        PhotosPicker(selection: $selectedItem, matching: .images, photoLibrary: .shared()) {
                            if let image = selectedImage {
                                // Show selected image
                                ZStack(alignment: .topTrailing) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 400)
                                        .clipped()
                                    
                                    // Change Photo button
                                    Button {
                                        selectedItem = nil
                                        selectedImage = nil
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: "photo")
                                            Text("Change")
                                        }
                                        .font(.qSubheadline)
                                        .fontWeight(.medium)
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 8)
                                        .background(.ultraThinMaterial)
                                        .cornerRadius(20)
                                    }
                                    .padding(16)
                                }
                            } else {
                                // Empty state - tap to add photo
                                VStack(spacing: 20) {
                                    Image(systemName: "camera.fill")
                                        .font(.quicksand(60))
                                        .foregroundStyle(
                                            LinearGradient(
                                                colors: [DarentsDesign.Colors.brand, DarentsDesign.Colors.sage],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                    
                                    VStack(spacing: 8) {
                                        Text("Add a Photo")
                                            .font(.qTitle3)
                                            .fontWeight(.semibold)
                                        
                                        Text("Tap to select from your library")
                                            .font(.qSubheadline)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 300)
                                .background(DarentsDesign.Colors.card)
                            }
                        }
                        .onChange(of: selectedItem) { newItem in
                            Task { await loadImage(from: newItem) }
                        }
                        
                        // Content Section
                        VStack(spacing: 24) {
                            // Caption
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Image(systemName: "text.alignleft")
                                        .font(.qBody)
                                        .foregroundColor(.secondary)
                                    Text("Caption")
                                        .font(.qHeadline)
                                }
                                
                                ZStack(alignment: .topLeading) {
                                    if caption.isEmpty {
                                        Text("Share what's happening...")
                                            .foregroundColor(.secondary.opacity(0.5))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 9)
                                    }
                                    
                                    TextEditor(text: $caption)
                                        .frame(minHeight: 100)
                                        .focused($captionIsFocused)
                                        .scrollContentBackground(.hidden)
                                }
                                .padding(8)
                                .background(DarentsDesign.Colors.card)
                                .cornerRadius(12)
                            }
                            
                            // Audience Selector
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Image(systemName: "person.2")
                                        .font(.qBody)
                                        .foregroundColor(.secondary)
                                    Text("Share With")
                                        .font(.qHeadline)
                                }
                                
                                VStack(spacing: 12) {
                                    ForEach(PostAudience.allCases) { aud in
                                        AudienceButton(
                                            audience: aud,
                                            isSelected: audience == aud,
                                            householdName: currentHousehold?.name
                                        ) {
                                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                                audience = aud
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(20)
                    }
                }
                
                // Success overlay
                if showingSuccess {
                    ZStack {
                        Color.black.opacity(0.3)
                            .ignoresSafeArea()
                        
                        VStack(spacing: 16) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.quicksand(60))
                                .foregroundColor(DarentsDesign.Colors.success)
                            
                            Text("Posted!")
                                .font(.qTitle2)
                                .fontWeight(.bold)
                        }
                        .padding(40)
                        .background(.regularMaterial)
                        .cornerRadius(20)
                    }
                    .transition(.opacity)
                }
            }
            .navigationTitle("Create Post")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        captionIsFocused = false
                        postNow()
                    } label: {
                        if isPosting {
                            ProgressView()
                        } else {
                            Text("Post")
                                .fontWeight(.semibold)
                                .foregroundColor(canPost ? .blue : .secondary)
                        }
                    }
                    .disabled(!canPost || isPosting)
                }
                
                ToolbarItem(placement: .keyboard) {
                    Button("Done") {
                        captionIsFocused = false
                    }
                }
            }
            .onAppear(perform: loadHousehold)
        }
    }
    
    private var canPost: Bool {
        // Must have either an image or non-empty caption
        return selectedImage != nil || !caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private func loadHousehold() {
        guard let userId = firebaseManager.currentUserId else { return }
        firebaseManager.fetchUserData(userId: userId) { profile, _, _ in
            guard let householdId = profile?.primaryHouseholdId else { return }
            firebaseManager.fetchHousehold(householdId: householdId) { result in
                if case .success(let h) = result {
                    DispatchQueue.main.async { self.currentHousehold = h }
                }
            }
        }
    }
    
    private func postNow() {
        guard !isPosting else { return }
        guard canPost else { return }
        
        if audience == .household && currentHousehold?.id == nil {
            // TODO: Show proper alert
            return
        }
        
        guard let userId = firebaseManager.currentUserId else { return }
        
        isPosting = true
        
        if let image = selectedImage {
            uploadImageAndCreatePost(image: image, userId: userId)
        } else {
            createPost(userId: userId, imageURL: nil)
        }
    }
    
    private func uploadImageAndCreatePost(image: UIImage, userId: String) {
        guard let imageData = image.jpegData(compressionQuality: 0.7) else {
            isPosting = false
            return
        }
        
        firebaseManager.uploadPostImage(imageData: imageData) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let imageURL):
                    self.createPost(userId: userId, imageURL: imageURL)
                case .failure(let error):
                    self.isPosting = false
                    print("❌ Failed to upload image: \(error.localizedDescription)")
                }
            }
        }
    }
    
    private func createPost(userId: String, imageURL: String?) {
        let post = SocialPost(
            id: nil,
            userId: userId,
            householdId: audience == .household ? currentHousehold?.id : nil,
            audience: audience,
            caption: caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : caption,
            imageURL: imageURL,
            timestamp: Date().timeIntervalSince1970
        )
        
        firebaseManager.createSocialPost(post: post) { error in
            DispatchQueue.main.async {
                self.isPosting = false
                if let error = error {
                    print("❌ Failed to create post: \(error.localizedDescription)")
                } else {
                    self.showSuccess()
                }
            }
        }
    }
    
    private func showSuccess() {
        withAnimation {
            showingSuccess = true
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation {
                showingSuccess = false
            }
            self.resetForm()
        }
    }
    
    private func resetForm() {
        caption = ""
        selectedItem = nil
        selectedImage = nil
        audience = .household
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

// MARK: - Audience Button

struct AudienceButton: View {
    let audience: PostAudience
    let isSelected: Bool
    let householdName: String?
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                // Icon
                ZStack {
                    Circle()
                        .fill(isSelected ? audience.color.opacity(0.15) : DarentsDesign.Colors.cream)
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: audience.systemImage)
                        .font(.quicksand(18))
                        .foregroundColor(isSelected ? audience.color : .secondary)
                }
                
                // Text
                VStack(alignment: .leading, spacing: 3) {
                    Text(audience.title)
                        .font(.qBody)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .foregroundColor(.primary)
                    
                    Text(audience.description(householdName: householdName))
                        .font(.qCaption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Checkmark
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.qTitle3)
                        .foregroundColor(audience.color)
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? audience.color.opacity(0.05) : DarentsDesign.Colors.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? audience.color : DarentsDesign.Colors.honeyTint, lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - PostAudience Extensions

extension PostAudience {
    var color: Color {
        switch self {
        case .household: return DarentsDesign.Colors.brand
        case .friends: return DarentsDesign.Colors.plum
        case .everyone: return DarentsDesign.Colors.sage
        }
    }
    
    func description(householdName: String?) -> String {
        switch self {
        case .household:
            if let name = householdName {
                return "Only \(name) members"
            }
            return "Your household members"
        case .friends:
            return "Your friends can see this"
        case .everyone:
            return "Anyone on Darents can see this"
        }
    }
}

#Preview {
    PostComposerView()
}

