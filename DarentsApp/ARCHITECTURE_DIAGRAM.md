# System Architecture Diagram

## Data Flow Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                        USER JOURNEY                              │
└─────────────────────────────────────────────────────────────────┘

1. SIGN UP / SIGN IN
   ┌──────────┐
   │   User   │ ──► Firebase Auth ──► Creates user document
   └──────────┘

2. CREATE PROFILE
   ┌──────────┐
   │   User   │ ──► Creates HumanProfile ──► Stored in humanProfiles/
   └──────────┘

3. CREATE OR JOIN HOUSEHOLD
   Option A: Create
   ┌──────────┐
   │   User   │ ──► Creates Household ──► Generates invite code
   └──────────┘        │
                       └──► Updates user.primaryHouseholdId
   
   Option B: Join
   ┌──────────┐
   │   User   │ ──► Enters invite code ──► Adds to household.memberIds
   └──────────┘                          ──► Updates user.householdIds

4. ADD PETS
   ┌──────────┐
   │   User   │ ──► Creates Pet ──► Stored in pets/ with householdId
   └──────────┘        │
                       └──► Updates household.petIds[]

5. LOG ACTIVITIES
   ┌──────────┐
   │   User   │ ──► Creates Activity ──► Stored in activities/
   └──────────┘        │                   with householdId + userId
                       └──► Visible to all household members
```

## Data Structure Relationships

```
┌─────────────┐
│    User     │
│ (Firebase   │
│   Auth)     │
└──────┬──────┘
       │
       │ has
       │
       ▼
┌─────────────┐           ┌──────────────┐
│ UserProfile │◄─────────►│ HumanProfile │
│             │   links   │              │
│ - email     │           │ - name       │
│ - primary   │           │ - role       │
│   Household │           │ - userId     │
│   Id        │           │ - household  │
│ - household │           │   Id         │
│   Ids[]     │           └──────┬───────┘
└──────┬──────┘                  │
       │                         │ belongs to
       │ member of               │
       │                         │
       ▼                         ▼
┌─────────────────────────────────────┐
│           Household                 │
│                                     │
│ - name                              │
│ - createdBy (userId)                │
│ - memberIds[] ──────────────────┐   │
│ - petIds[]                      │   │
│ - inviteCode (6 chars)          │   │
│ - settings                      │   │
│   • allowMembersToAddPets       │   │
│   • allowMembersToInviteOthers  │   │
│   • notificationsEnabled        │   │
└────┬────────────────────────────┼───┘
     │                            │
     │ has                        └─────┐
     │                                  │ contains
     ▼                                  │
┌─────────────┐                         │
│     Pet     │                         │
│             │                         │
│ - name      │                         │
│ - species   │                         │
│ - breed     │                         │
│ - household │◄────────────────────────┘
│   Id        │
└──────┬──────┘
       │
       │ tracked by
       │
       ▼
┌─────────────────┐
│   Activity      │
│                 │
│ - type          │
│ - timestamp     │
│ - notes         │
│ - petId         │
│ - householdId   │
│ - performedBy   │
│   UserId        │
└─────────────────┘
```

## Multi-User Scenario

```
Household: "Smith Family"
Invite Code: XYZ789

┌──────────────────────────────────────────────────────────────┐
│                                                              │
│  User 1: Sarah                User 2: John                  │
│  Role: Pet Parent             Role: Caretaker              │
│                                                              │
│  ┌─────────────┐              ┌─────────────┐              │
│  │ Creates     │              │ Joins with  │              │
│  │ Household   │◄────────────►│ Invite Code │              │
│  └─────────────┘              └─────────────┘              │
│         │                            │                      │
│         │                            │                      │
│         └────────┬───────────────────┘                      │
│                  │                                          │
│                  ▼                                          │
│         ┌─────────────────┐                                │
│         │  Smith Family   │                                │
│         │  Household      │                                │
│         │                 │                                │
│         │  Members:       │                                │
│         │  - Sarah        │                                │
│         │  - John         │                                │
│         └────────┬────────┘                                │
│                  │                                          │
│                  ▼                                          │
│         ┌─────────────────┐                                │
│         │      Pets       │                                │
│         │  - Max (Dog)    │                                │
│         │  - Luna (Cat)   │                                │
│         └────────┬────────┘                                │
│                  │                                          │
│                  ▼                                          │
│         ┌─────────────────┐                                │
│         │   Activities    │                                │
│         │                 │                                │
│         │  Walk (Sarah)   │                                │
│         │  Food (John)    │                                │
│         │  Vet (Sarah)    │                                │
│         └─────────────────┘                                │
│                                                              │
│  Both users see all pets and all activities                │
│  Attribution shows who did what                            │
└──────────────────────────────────────────────────────────────┘
```

## View Architecture

```
ContentView
    │
    ├── If Not Authenticated
    │   └── AuthenticationView
    │       ├── Email/Password Fields
    │       └── Sign In/Sign Up Buttons
    │
    └── If Authenticated
        └── MainTabView
            │
            ├── Tab 1: TrackingView
            │   ├── ModernPetSelectorView
            │   ├── ViewMode Picker (Timeline/Calendar)
            │   ├── ActivitiesTimelineView
            │   │   └── EnhancedActivityCard (shows who performed)
            │   └── ActivitiesCalendarView
            │       ├── CalendarMonthView
            │       └── EnhancedActivityCard
            │
            ├── Tab 2: PetsView
            │   ├── List of Pets
            │   └── AddPetView (sheet)
            │
            └── Tab 3: ProfileManagementView
                ├── ProfileHeaderCard
                │   ├── Avatar
                │   ├── Name & Role
                │   └── Edit Button
                │
                ├── Household Cards
                │   └── (tap) ──► HouseholdDetailView
                │                     │
                │                     ├── Overview Tab
                │                     │   ├── Stats Cards
                │                     │   ├── Invite Section
                │                     │   └── Recent Activities
                │                     │
                │                     ├── Members Tab
                │                     │   └── HouseholdMemberRow
                │                     │
                │                     ├── Pets Tab
                │                     │   ├── HouseholdPetRow
                │                     │   └── AddHouseholdPetView
                │                     │
                │                     └── Activities Tab
                │                         └── HouseholdActivityRow
                │
                ├── Create Household Button
                │   └── CreateHouseholdView (sheet)
                │
                └── Join Household Button
                    └── JoinHouseholdView (sheet)
```

## State Management Flow

```
TrackingView State:
- selectedPet: PetProfile?
- pets: [PetProfile]           ◄── Loaded from household
- activities: [ActivityLog]     ◄── Filtered by pet + household
- currentHousehold: Household?  ◄── User's primary household
- householdMembers: [Human...]  ◄── For showing who did what

Data Loading Chain:
loadPets()
    │
    ├──► fetchUserData()
    │        └──► Get primaryHouseholdId
    │
    ├──► fetchHousehold()
    │        └──► Load household details
    │
    ├──► fetchHouseholdMembers()
    │        └──► Load member profiles
    │
    └──► fetchHouseholdPets()
             └──► Load all household pets
                     │
                     └──► Auto-select first pet
                             │
                             └──► loadActivities()
                                      │
                                      └──► fetchHouseholdActivities()
                                               │
                                               └──► Filter by selected pet
```

## Firebase Integration Points

```
FirebaseManager Methods Used:

Authentication:
- signIn(email:password:)
- signUp(email:password:)
- signOut()

User Management:
- fetchUserData(userId:completion:)
- saveUserData(userProfile:petProfiles:completion:)

Household Operations:
- createHousehold(name:completion:)
- fetchHousehold(householdId:completion:)
- fetchUserHouseholds(completion:)
- joinHousehold(inviteCode:completion:)
- updateHouseholdSettings(householdId:settings:completion:)

Human Profiles:
- saveHumanProfile(profile:householdId:completion:)
- fetchHouseholdMembers(householdId:completion:)

Pet Management:
- fetchHouseholdPets(householdId:completion:)
- addPetToHousehold(pet:householdId:completion:)

Activity Tracking:
- createHouseholdActivity(activity:householdId:completion:)
- fetchHouseholdActivities(householdId:limit:completion:)
```

## Permission Flow

```
User Action: Add Pet to Household

┌──────────┐
│   User   │
│  taps    │
│ "Add Pet"│
└────┬─────┘
     │
     ▼
┌────────────────────┐
│ Check if user is   │
│ in household       │
└────┬───────┬───────┘
     │       │
     YES     NO ──► Show error
     │
     ▼
┌────────────────────┐
│ Show add pet form  │
└────┬───────────────┘
     │
     │ User fills form
     ▼
┌────────────────────┐
│ Create pet with    │
│ householdId        │
└────┬───────────────┘
     │
     ▼
┌────────────────────┐
│ Firebase Security  │
│ Rules check:       │
│ - Is user authed?  │
│ - Is user member?  │
│ - Valid household? │
└────┬───────┬───────┘
     │       │
     PASS    FAIL ──► Permission denied
     │
     ▼
┌────────────────────┐
│ Pet saved to       │
│ Firestore          │
└────┬───────────────┘
     │
     ▼
┌────────────────────┐
│ Update household   │
│ petIds array       │
└────┬───────────────┘
     │
     ▼
┌────────────────────┐
│ UI refreshes       │
│ Pet appears for    │
│ all members        │
└────────────────────┘
```

## Key Design Decisions

1. **Household-Centric Model**
   - Pets belong to households, not users
   - Activities are logged to households
   - Enables true collaboration

2. **User Attribution**
   - Every activity records who performed it
   - Displayed as "You" or member name
   - Builds accountability and awareness

3. **Primary Household**
   - Users can have multiple households (future)
   - Currently uses primaryHouseholdId
   - Easy to extend to multi-household switching

4. **Invite Code System**
   - Simple 6-character codes
   - No email/contact lookup needed
   - Easy to share via any method

5. **Flexible Roles**
   - Roles are descriptive, not prescriptive
   - Used for display, not permissions
   - Household settings control actual permissions

6. **Separate Profile Types**
   - UserProfile: Auth-related data
   - HumanProfile: Display information for household
   - Keeps concerns separated
```
