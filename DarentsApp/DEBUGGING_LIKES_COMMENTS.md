# 🔍 Debugging Guide: Likes & Comments Not Persisting

## What We've Fixed

### 1. **Enhanced Logging**
The app now logs detailed information to the Xcode console:

#### For Likes:
```
🔄 Toggle like tapped for post: [postId]
   Current user ID: [userId]
   Currently liked: false
   Current like count: 0
   Optimistic update: nowLiked=true, newCount=1
✅ Firebase update successful!
🔄 Triggering reload from server...
🔄 Reloading post data...
✅ Reloaded 3 posts from server
   Post ABC123: 1 likes, liked by: userXYZ
```

#### For Comments:
```
💬 Posting comment to post: [postId]
   User ID: [userId]
   Text: 'Great photo!'
✅ Comment posted to Firebase successfully!
🔄 Reloading comments...
📢 Notifying parent of new comment...
```

### 2. **Force UI Re-rendering**
Changed the post card ID to include like count:
```swift
.id("\(post.id ?? "")-\(post.likeCount)-\(refreshTrigger)")
```

This forces SwiftUI to recreate the card when likes change.

### 3. **Better Timing**
- Added delays to allow Firebase to commit changes
- Added `refreshTrigger` to force UI updates

---

## 🧪 Testing Steps

### Test Likes:

1. **Open Xcode Console** (View → Debug Area → Activate Console)
2. **Tap the Like button** on a post
3. **Watch for these logs:**
   - `🔄 Toggle like tapped` - Button was pressed
   - `✅ Firebase update successful!` - Saved to database
   - `🔄 Triggering reload from server...` - Fetching updated data
   - `✅ Reloaded X posts from server` - Got fresh data
   - Look for your post ID and see if it shows your user ID in the likes array

4. **Pull down to refresh** the feed
5. **Check if the heart is still filled/red**

### Test Comments:

1. **Tap Comment button** on a post
2. **Type a comment** and tap send
3. **Watch for these logs:**
   - `💬 Posting comment to post:` - Starting to post
   - `✅ Comment posted to Firebase successfully!` - Saved to database
   - `🔄 Reloading comments...` - Fetching comments
   - `📢 Notifying parent of new comment...` - Updating feed

4. **Close the comment sheet**
5. **Check if comment count increased** on the feed card
6. **Reopen comments** to verify your comment appears

---

## ❌ Common Issues & Solutions

### Issue 1: "Firebase update successful" but no likes persist

**Symptom:** Logs show success but heart empties after reload

**Possible Causes:**
1. **Firestore Security Rules** are blocking writes
2. **User ID mismatch** - check the logged user IDs

**Solution:**
```bash
# Check Firebase Console → Firestore → Rules
# Temporarily use this for testing (NOT for production):

rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /{document=**} {
      allow read, write: if request.auth != null;
    }
  }
}
```

### Issue 2: "No post ID available"

**Symptom:** See `❌ No post ID available` in console

**Cause:** Post document doesn't have an ID

**Solution:**
- Check Firebase Console → Firestore → socialPosts collection
- Verify each document has an auto-generated ID
- Make sure `@DocumentID var id: String?` is set in `SocialPost` model

### Issue 3: "No current user ID"

**Symptom:** See `❌ No current user ID` in console

**Cause:** User isn't authenticated

**Solution:**
- Verify user is logged in
- Check `FirebaseManager.shared.currentUserId` returns a value
- May need to re-authenticate

### Issue 4: Comments post but don't show up

**Symptom:** See success message but comments list stays empty

**Possible Causes:**
1. Comments saved to wrong collection
2. Household ID mismatch
3. Query filtering out comments

**Debug:**
1. Check Firebase Console → Firestore → comments collection
2. Look for your comment document
3. Verify `postId` matches the post's ID
4. Check `userId` matches your auth user ID

---

## 🔧 Advanced Debugging

### Check Firestore Data Directly

1. Open **Firebase Console** (https://console.firebase.google.com)
2. Go to **Firestore Database**
3. Find your post in `socialPosts` collection
4. Look at the `likes` array - it should contain user IDs
5. Check `comments` collection - filter by `postId`

### Verify Current User ID

Add this temporary code to see the current user:
```swift
.onAppear {
    print("🔑 Current User ID: \(firebaseManager.currentUserId ?? "NOT LOGGED IN")")
}
```

### Check Network Activity

1. In Xcode, go to **Debug Navigator** (Cmd+7)
2. Run the app
3. Click **Network** to see all Firebase requests
4. Look for errors (red icons)

### Enable Firestore Debug Logging

Add to AppDelegate or App init:
```swift
import FirebaseCore

FirebaseConfiguration.shared.setLoggerLevel(.debug)
```

---

## 📊 Expected Console Output (Success)

### When Liking a Post:
```
🔄 Toggle like tapped for post: abc123xyz
   Current user ID: user_789
   Currently liked: false
   Current like count: 0
   Optimistic update: nowLiked=true, newCount=1
✅ Firebase update successful!
🔄 Triggering reload from server...
🔄 Reloading post data...
✅ Reloaded 3 posts from server
   Post abc123xyz: 1 likes, liked by: user_789
```

### When Commenting:
```
💬 Posting comment to post: abc123xyz
   User ID: user_789
   Text: 'Cute dog!'
✅ Comment posted to Firebase successfully!
🔄 Reloading comments...
✅ Loaded 5 member profiles
📢 Notifying parent of new comment...
🔄 Reloading post data...
✅ Reloaded 3 posts from server
```

---

## 🚨 Critical Checkpoints

**Before anything else, verify:**

1. ✅ User is logged in (`currentUserId` is not nil)
2. ✅ Post has an ID (`post.id` is not nil)
3. ✅ Firestore rules allow authenticated writes
4. ✅ Network connection is active
5. ✅ Firebase project is correctly configured

---

## 📝 Next Steps

1. **Run the app**
2. **Open Xcode console**
3. **Try liking a post**
4. **Copy ALL console output** and share it if still having issues
5. **Check Firebase Console** to see if data is actually being saved

The verbose logging should tell us exactly where the problem is!
