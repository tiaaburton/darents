# Firebase Setup Guide for Darents App

## 🔥 Firestore Security Rules

### Quick Fix (Development Only)
If you need to test quickly, use these rules (not secure for production):

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /{document=**} {
      allow read, write: if request.auth != null;
    }
  }
}
```

### Production-Ready Rules (Recommended)
Use these secure rules for production:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Helper function to check if user is authenticated
    function isAuthenticated() {
      return request.auth != null;
    }
    
    // Helper function to check if user owns the document
    function isOwner(userId) {
      return isAuthenticated() && request.auth.uid == userId;
    }
    
    // Users collection - users can only read/write their own profile
    match /users/{userId} {
      allow read, write: if isOwner(userId);
      
      // Pets subcollection under users
      match /pets/{petId} {
        allow read, write: if isOwner(userId);
      }
      
      // Activities subcollection under users
      match /activities/{activityId} {
        allow read, write: if isOwner(userId);
      }
    }
    
    // Standalone pets collection (if using household structure)
    match /pets/{petId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update, delete: if isAuthenticated() && 
        (resource.data.householdId == null || 
         exists(/databases/$(database)/documents/households/$(resource.data.householdId)) &&
         request.auth.uid in get(/databases/$(database)/documents/households/$(resource.data.householdId)).data.memberIds);
    }
    
    // Households collection
    match /households/{householdId} {
      allow read: if isAuthenticated() && 
        request.auth.uid in resource.data.memberIds;
      allow create: if isAuthenticated();
      allow update: if isAuthenticated() && 
        request.auth.uid in resource.data.memberIds;
      allow delete: if isAuthenticated() && 
        request.auth.uid == resource.data.createdBy;
    }
    
    // Human profiles collection
    match /humanProfiles/{profileId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update, delete: if isAuthenticated() && 
        resource.data.userId == request.auth.uid;
    }
    
    // Activities collection (standalone)
    match /activities/{activityId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update, delete: if isAuthenticated() && 
        resource.data.performedByUserId == request.auth.uid;
    }
    
    // Feed collection - public read, authenticated write
    match /feed/{postId} {
      allow read: if true;
      allow create: if isAuthenticated();
      allow update, delete: if false;
    }
  }
}
```

## 📋 How to Update Rules

1. Go to [Firebase Console](https://console.firebase.google.com)
2. Select your project "DarentsApp"
3. Click **Firestore Database** in left sidebar
4. Click the **Rules** tab at the top
5. Copy and paste the rules above
6. Click **Publish**

## 🗄️ Firestore Database Structure

Your app uses this structure:

```
/users/{userId}
  ├── email: string
  ├── displayName: string
  ├── primaryHouseholdId: string
  └── /pets/{petId}
      ├── name: string
      ├── species: string
      ├── breed: string
      └── birthdate: timestamp
  └── /activities/{activityId}
      ├── type: string
      ├── timestamp: timestamp
      ├── notes: string
      └── petId: string

/households/{householdId}
  ├── name: string
  ├── createdBy: string
  ├── memberIds: array
  ├── petIds: array
  └── inviteCode: string

/pets/{petId} (standalone for household sharing)
  ├── name: string
  ├── species: string
  ├── householdId: string
  └── ...

/activities/{activityId} (standalone for household sharing)
  ├── type: string
  ├── timestamp: timestamp
  ├── householdId: string
  ├── petId: string
  └── performedByUserId: string

/feed/{postId}
  ├── petName: string
  ├── activityType: string
  ├── timestamp: double
  └── notes: string
```

## 🔐 Firebase Authentication Setup

Make sure you have enabled these sign-in methods:

1. Go to **Authentication** in Firebase Console
2. Click **Sign-in method** tab
3. Enable:
   - ✅ Email/Password
   - ✅ Google (optional)
   - ✅ Apple (optional)

## ✅ Testing Checklist

After updating rules:

- [ ] Sign in with email/password
- [ ] Add a pet in the Pets tab
- [ ] See the pet appear in the list
- [ ] Go to Track tab and select the pet
- [ ] Log a food activity
- [ ] Log a medication activity
- [ ] Check Firestore console to see the data

## 🐛 Troubleshooting

### "Insufficient permissions" error
- Make sure you published the security rules
- Verify the user is authenticated (check Profile tab for User ID)
- Check Xcode console for detailed error messages

### "User not authenticated" error
- Sign out and sign back in
- Check Firebase Console > Authentication to see if user exists

### Pets not showing up
- Check Firestore Console > Database to see if data was saved
- Look in `/users/{userId}/pets/` collection
- Check Xcode console for errors

## 📱 App Structure

```
DarentsApp
├── Models.swift (Data models)
├── FirebaseManager.swift (Firebase operations)
├── AppleSignInDelegate.swift (Apple auth)
├── DarentsApp.swift (App entry point)
├── ContentView.swift (Root view with tabs)
└── TrackingView.swift (Food & medication tracking)
```

## 🚀 Next Steps

1. Update Firestore security rules (see above)
2. Test adding a pet
3. Test tracking food and medication
4. Optional: Add more features like photo uploads, reminders, etc.
