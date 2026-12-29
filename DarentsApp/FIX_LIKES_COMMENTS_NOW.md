# 🔥 FIX LIKES & COMMENTS RIGHT NOW

## The Problem

Your Firestore security rules are blocking likes and comments because:
- **Likes**: Only the post owner can update the post, but when YOU like someone else's post, you're not the owner
- **Comments**: The comments collection rules might not exist or be too restrictive

## The Solution (5 Minutes)

### Step 1: Open Firebase Console
1. Go to: https://console.firebase.google.com
2. Select your project
3. Click **Firestore Database** in the left menu
4. Click the **Rules** tab at the top

### Step 2: Copy the NEW Rules

Open the file `FIRESTORE_RULES.txt` in this project and copy **THE ENTIRE FILE**.

### Step 3: Paste & Publish

1. **Select all** the existing rules in Firebase Console (Cmd+A / Ctrl+A)
2. **Delete** the old rules
3. **Paste** the new rules from `FIRESTORE_RULES.txt`
4. Click **Publish** button at the top

### Step 4: Test Immediately

1. Run your app
2. Try liking a post
3. Check Xcode console for: `✅ Firebase update successful!`
4. Pull down to refresh the feed
5. The like should now STAY on the post! ❤️

---

## What Changed in the Rules

### Before (BROKEN):
```javascript
match /socialPosts/{postId} {
  // Users can update their own posts
  allow update: if resource.data.userId == request.auth.uid;
}
```

**Problem**: You can only update YOUR OWN posts, so you can't like other people's posts!

### After (FIXED):
```javascript
match /socialPosts/{postId} {
  allow update: if isSignedIn() && (
    // Owner can update anything
    resource.data.userId == request.auth.uid ||
    // Anyone can update ONLY likes array to add/remove themselves
    (request.resource.data.diff(resource.data).affectedKeys().hasOnly(['likes']) &&
     (request.resource.data.likes.toSet().difference(resource.data.get('likes', []).toSet()) == [request.auth.uid].toSet() ||
      resource.data.get('likes', []).toSet().difference(request.resource.data.likes.toSet()) == [request.auth.uid].toSet()))
  );
}
```

**Now**: 
- Post owner can change anything ✅
- ANY user can like/unlike (but ONLY change the likes array) ✅

### New Comments Rules:
```javascript
match /comments/{commentId} {
  allow create: if isSignedIn() && 
    request.resource.data.userId == request.auth.uid;
  allow read: if isSignedIn();
  allow update: if resource.data.userId == request.auth.uid;
  allow delete: if resource.data.userId == request.auth.uid;
}
```

---

## ⚠️ IMPORTANT

**You MUST update Firebase Console rules** - the file in your project is just a reference!

The actual rules that protect your database are in Firebase Console.

---

## 🧪 Testing Checklist

After updating rules:

- [ ] Like a post → See "✅ Firebase update successful!" in console
- [ ] Refresh feed (pull down) → Like is still there
- [ ] Unlike the post → Like disappears
- [ ] Post a comment → Comment appears in the list
- [ ] Close and reopen comments → Comment is still there
- [ ] Check Firebase Console → See your user ID in the likes array

---

## 🆘 Still Not Working?

### 1. Check Console for Errors

Look for these in Xcode console:
- `❌ Firebase error: Missing or insufficient permissions`
- `❌ No current user ID`
- `❌ No post ID available`

### 2. Verify Rules Published

1. Go back to Firebase Console → Firestore → Rules
2. Make sure you clicked **Publish**
3. Check the "Last published" timestamp - should be recent

### 3. Hard Refresh the App

1. Stop the app completely (Cmd+.)
2. Clean build folder (Cmd+Shift+K)
3. Rebuild (Cmd+B)
4. Run again

### 4. Check Authentication

Add this to verify user is logged in:
```swift
.onAppear {
    if let userId = FirebaseManager.shared.currentUserId {
        print("✅ Logged in as: \(userId)")
    } else {
        print("❌ NOT LOGGED IN!")
    }
}
```

---

## 🎯 Expected Behavior After Fix

### Liking a Post:
```
Console Output:
🔄 Toggle like tapped for post: abc123
   Current user ID: user_789
   Currently liked: false
   Current like count: 0
   Optimistic update: nowLiked=true, newCount=1
✅ Firebase update successful!
🔄 Triggering reload from server...
🔄 Reloading post data...
✅ Reloaded 3 posts from server
   Post abc123: 1 likes, liked by: user_789
```

UI: Heart turns red ❤️ and stays red after refresh

### Posting a Comment:
```
Console Output:
💬 Posting comment to post: abc123
   User ID: user_789
   Text: 'Cute dog!'
✅ Comment posted to Firebase successfully!
🔄 Reloading comments...
📢 Notifying parent of new comment...
```

UI: Comment appears in list and stays there

---

## 📝 Summary

**The fix is literally just updating the Firestore rules in Firebase Console.**

The code is working fine - it's the database permissions that were blocking saves!

Copy `FIRESTORE_RULES.txt` → Paste in Firebase Console → Publish → Done! 🎉
