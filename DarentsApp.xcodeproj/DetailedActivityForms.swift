//
//  DetailedActivityForms.swift
//  DarentsApp
//
//  Created by Tia Burton on 1/7/26.
//

import SwiftUI

// MARK: - Detailed Potty Log Form
struct DetailedPottyLogForm: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var viewModel: ActivityViewModel
    
    @State private var pottyType: PottyLog.PottyType = .both
    @State private var consistency: PottyLog.PoopConsistency = .normal
    @State private var color: PottyLog.PoopColor = .brown
    @State private var hadAccident: Bool = false
    @State private var location: String = ""
    @State private var notes: String = ""
    @State private var concernsNoted: Bool = false
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Potty Details")) {
                    Picker("Type", selection: $pottyType) {
                        ForEach(PottyLog.PottyType.allCases, id: \.self) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    
                    TextField("Location", text: $location)
                        .foregroundColor(.primary)
                    
                    Toggle("Had accident indoors?", isOn: $hadAccident)
                }
                
                // Only show poop details if applicable
                if pottyType == .poop || pottyType == .both {
                    Section(header: Text("Stool Details")) {
                        Picker("Consistency", selection: $consistency) {
                            ForEach(PottyLog.PoopConsistency.allCases, id: \.self) { consistency in
                                Text(consistency.rawValue).tag(consistency)
                            }
                        }
                        
                        Picker("Color", selection: $color) {
                            ForEach(PottyLog.PoopColor.allCases, id: \.self) { color in
                                HStack {
                                    Text(color.rawValue)
                                    if color.medicalConcern {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .foregroundColor(.orange)
                                            .font(.caption)
                                    }
                                }
                                .tag(color)
                            }
                        }
                        
                        if consistency.medicalConcern || color.medicalConcern {
                            HStack {
                                Image(systemName: "info.circle.fill")
                                    .foregroundColor(.orange)
                                Text("These findings may require veterinary attention")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                
                Section(header: Text("Additional Notes")) {
                    Toggle("Flag for vet review", isOn: $concernsNoted)
                    
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $notes)
                            .frame(minHeight: 100)
                            .foregroundColor(.primary)
                            .scrollContentBackground(.hidden)
                        
                        if notes.isEmpty {
                            Text("Any additional observations...")
                                .foregroundColor(.gray.opacity(0.6))
                                .padding(.top, 8)
                                .padding(.leading, 4)
                                .allowsHitTesting(false)
                        }
                    }
                }
            }
            .navigationTitle("Log Potty Break")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        savePottyLog()
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func savePottyLog() {
        guard let petIdString = viewModel.pet?.id,
              let petId = UUID(uuidString: petIdString) else {
            return
        }
        
        let log = PottyLog(
            petId: petIdString,
            timestamp: Date(),
            type: pottyType,
            consistency: (pottyType == .poop || pottyType == .both) ? consistency : nil,
            color: (pottyType == .poop || pottyType == .both) ? color : nil,
            hadAccident: hadAccident,
            location: location,
            notes: notes,
            concernsNoted: concernsNoted
        )
        
        // Create generic ActivityLog for backward compatibility
        let activityLog = ActivityLog(
            type: .potty,
            timestamp: Date(),
            notes: generatePottyNotes(log),
            petId: petId,
            pottyLogId: log.id
        )
        
        viewModel.activityLog.append(activityLog)
        // TODO: Save detailed potty log to Firestore
    }
    
    private func generatePottyNotes(_ log: PottyLog) -> String {
        var notesArray: [String] = [log.type.rawValue]
        if let consistency = log.consistency {
            notesArray.append("Consistency: \(consistency.rawValue)")
        }
        if let color = log.color {
            notesArray.append("Color: \(color.rawValue)")
        }
        if log.hadAccident {
            notesArray.append("⚠️ Indoor accident")
        }
        if log.concernsNoted {
            notesArray.append("🏥 Flagged for vet")
        }
        return notesArray.joined(separator: " • ")
    }
}

// MARK: - Detailed Walk Log Form
struct DetailedWalkLogForm: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var viewModel: ActivityViewModel
    
    @State private var duration: TimeInterval = 1800 // 30 minutes default
    @State private var distance: String = ""
    @State private var route: String = ""
    @State private var weather: WalkLog.WeatherCondition = .sunny
    @State private var energyLevel: WalkLog.EnergyLevel = .normal
    @State private var behaviorNotes: String = ""
    @State private var hadPottyBreak: Bool = false
    @State private var encountersWithOtherDogs: Bool = false
    @State private var notes: String = ""
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Walk Details")) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Duration: \(formatDuration(duration))")
                            .font(.headline)
                        Slider(value: $duration, in: 300...7200, step: 300) // 5 min to 2 hours
                            .accentColor(.blue)
                        HStack {
                            Text("5 min")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("2 hrs")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    TextField("Distance (optional)", text: $distance)
                        .keyboardType(.decimalPad)
                        .foregroundColor(.primary)
                    
                    TextField("Route/Location", text: $route)
                        .foregroundColor(.primary)
                }
                
                Section(header: Text("Conditions")) {
                    Picker("Weather", selection: $weather) {
                        ForEach(WalkLog.WeatherCondition.allCases, id: \.self) { condition in
                            Text(condition.rawValue).tag(condition)
                        }
                    }
                    
                    Picker("Energy Level", selection: $energyLevel) {
                        ForEach(WalkLog.EnergyLevel.allCases, id: \.self) { level in
                            Text(level.rawValue).tag(level)
                        }
                    }
                }
                
                Section(header: Text("Behavior & Events")) {
                    Toggle("Had potty break", isOn: $hadPottyBreak)
                    Toggle("Encountered other dogs", isOn: $encountersWithOtherDogs)
                    
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $behaviorNotes)
                            .frame(minHeight: 80)
                            .foregroundColor(.primary)
                            .scrollContentBackground(.hidden)
                        
                        if behaviorNotes.isEmpty {
                            Text("Behavior notes...")
                                .foregroundColor(.gray.opacity(0.6))
                                .padding(.top, 8)
                                .padding(.leading, 4)
                                .allowsHitTesting(false)
                        }
                    }
                }
                
                Section(header: Text("Additional Notes")) {
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $notes)
                            .frame(minHeight: 80)
                            .foregroundColor(.primary)
                            .scrollContentBackground(.hidden)
                        
                        if notes.isEmpty {
                            Text("Any other observations...")
                                .foregroundColor(.gray.opacity(0.6))
                                .padding(.top, 8)
                                .padding(.leading, 4)
                                .allowsHitTesting(false)
                        }
                    }
                }
            }
            .navigationTitle("Log Walk")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveWalkLog()
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes) min"
        }
    }
    
    private func saveWalkLog() {
        guard let petIdString = viewModel.pet?.id,
              let petId = UUID(uuidString: petIdString) else {
            return
        }
        
        let log = WalkLog(
            petId: petIdString,
            timestamp: Date(),
            duration: duration,
            distance: Double(distance),
            route: route,
            weather: weather,
            energyLevel: energyLevel,
            behaviorNotes: behaviorNotes,
            hadPottyBreak: hadPottyBreak,
            encountersWithOtherDogs: encountersWithOtherDogs,
            notes: notes
        )
        
        let activityLog = ActivityLog(
            type: .walk,
            timestamp: Date(),
            notes: "\(formatDuration(duration)) walk • \(route)",
            petId: petId,
            walkLogId: log.id
        )
        
        viewModel.activityLog.append(activityLog)
        // TODO: Save detailed walk log to Firestore
    }
}

// MARK: - Detailed Medication Administration Form
struct DetailedMedicationLogForm: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var viewModel: ActivityViewModel
    
    @State private var medicationName: String = ""
    @State private var dosage: String = ""
    @State private var administeredBy: String = ""
    @State private var wasSuccessful: Bool = true
    @State private var administrationMethod: MedicationAdministrationLog.AdministrationMethod = .oral
    @State private var reaction: String = ""
    @State private var nextDueDate: Date = Date().addingTimeInterval(86400) // Tomorrow
    @State private var missedDose: Bool = false
    @State private var reasonIfMissed: String = ""
    @State private var notes: String = ""
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Medication Details")) {
                    TextField("Medication Name", text: $medicationName)
                        .foregroundColor(.primary)
                    
                    TextField("Dosage (e.g., 50mg)", text: $dosage)
                        .foregroundColor(.primary)
                    
                    TextField("Administered By", text: $administeredBy)
                        .foregroundColor(.primary)
                }
                
                Section(header: Text("Administration")) {
                    Picker("Method", selection: $administrationMethod) {
                        ForEach(MedicationAdministrationLog.AdministrationMethod.allCases, id: \.self) { method in
                            Text(method.rawValue).tag(method)
                        }
                    }
                    
                    Toggle("Successfully administered", isOn: $wasSuccessful)
                    
                    if !wasSuccessful {
                        Toggle("Missed dose", isOn: $missedDose)
                        
                        if missedDose {
                            TextField("Reason for missing", text: $reasonIfMissed)
                                .foregroundColor(.primary)
                        }
                    }
                }
                
                Section(header: Text("Follow-up")) {
                    DatePicker("Next dose due", selection: $nextDueDate, displayedComponents: [.date, .hourAndMinute])
                    
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $reaction)
                            .frame(minHeight: 80)
                            .foregroundColor(.primary)
                            .scrollContentBackground(.hidden)
                        
                        if reaction.isEmpty {
                            Text("Any reactions or side effects?")
                                .foregroundColor(.gray.opacity(0.6))
                                .padding(.top, 8)
                                .padding(.leading, 4)
                                .allowsHitTesting(false)
                        }
                    }
                }
                
                Section(header: Text("Additional Notes")) {
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $notes)
                            .frame(minHeight: 80)
                            .foregroundColor(.primary)
                            .scrollContentBackground(.hidden)
                        
                        if notes.isEmpty {
                            Text("Any other observations...")
                                .foregroundColor(.gray.opacity(0.6))
                                .padding(.top, 8)
                                .padding(.leading, 4)
                                .allowsHitTesting(false)
                        }
                    }
                }
            }
            .navigationTitle("Log Medication")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveMedicationLog()
                        dismiss()
                    }
                    .disabled(medicationName.isEmpty)
                }
            }
        }
    }
    
    private func saveMedicationLog() {
        guard let petIdString = viewModel.pet?.id,
              let petId = UUID(uuidString: petIdString) else {
            return
        }
        
        let log = MedicationAdministrationLog(
            petId: petIdString,
            medicationRecordId: "", // TODO: Link to existing medication record
            medicationName: medicationName,
            dosage: dosage,
            timestamp: Date(),
            administeredBy: administeredBy,
            wasSuccessful: wasSuccessful,
            administrationMethod: administrationMethod,
            reaction: reaction,
            nextDueDate: nextDueDate,
            notes: notes,
            missedDose: missedDose,
            reasonIfMissed: reasonIfMissed
        )
        
        let activityLog = ActivityLog(
            type: .medication,
            timestamp: Date(),
            notes: "\(medicationName) - \(dosage) • \(wasSuccessful ? "✓" : "✗")",
            petId: petId,
            medicationLogId: log.id
        )
        
        viewModel.activityLog.append(activityLog)
        // TODO: Save detailed medication log to Firestore
    }
}

// MARK: - Detailed Vaccination Log Form
struct DetailedVaccinationLogForm: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var viewModel: ActivityViewModel
    
    @State private var vaccineName: String = ""
    @State private var administeredBy: String = ""
    @State private var clinicName: String = ""
    @State private var batchNumber: String = ""
    @State private var certificateNumber: String = ""
    @State private var injectionSite: VaccinationAdministrationLog.InjectionSite = .leftShoulder
    @State private var nextDueDate: Date = Date().addingTimeInterval(31536000) // 1 year from now
    @State private var reaction: VaccinationAdministrationLog.VaccineReaction = .none
    @State private var reactionNotes: String = ""
    @State private var followUpRequired: Bool = false
    @State private var followUpDate: Date = Date().addingTimeInterval(1209600) // 2 weeks
    @State private var reminderSet: Bool = true
    @State private var notes: String = ""
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Vaccine Information")) {
                    Picker("Vaccine", selection: $vaccineName) {
                        ForEach(CommonVaccineType.allCases) { vaccine in
                            Text(vaccine.rawValue).tag(vaccine.rawValue)
                        }
                    }
                    
                    if vaccineName == CommonVaccineType.other.rawValue {
                        TextField("Enter vaccine name", text: $vaccineName)
                            .foregroundColor(.primary)
                    }
                    
                    TextField("Batch Number", text: $batchNumber)
                        .foregroundColor(.primary)
                    
                    TextField("Certificate Number", text: $certificateNumber)
                        .foregroundColor(.primary)
                }
                
                Section(header: Text("Administration Details")) {
                    TextField("Veterinarian", text: $administeredBy)
                        .foregroundColor(.primary)
                    
                    TextField("Clinic Name", text: $clinicName)
                        .foregroundColor(.primary)
                    
                    Picker("Injection Site", selection: $injectionSite) {
                        ForEach(VaccinationAdministrationLog.InjectionSite.allCases, id: \.self) { site in
                            Text(site.rawValue).tag(site)
                        }
                    }
                }
                
                Section(header: Text("Reaction")) {
                    Picker("Reaction Type", selection: $reaction) {
                        ForEach(VaccinationAdministrationLog.VaccineReaction.allCases, id: \.self) { reaction in
                            HStack {
                                Text(reaction.rawValue)
                                if reaction.requiresVetAttention {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundColor(.red)
                                        .font(.caption)
                                }
                            }
                            .tag(reaction)
                        }
                    }
                    
                    if reaction != .none {
                        ZStack(alignment: .topLeading) {
                            TextEditor(text: $reactionNotes)
                                .frame(minHeight: 80)
                                .foregroundColor(.primary)
                                .scrollContentBackground(.hidden)
                            
                            if reactionNotes.isEmpty {
                                Text("Describe the reaction...")
                                    .foregroundColor(.gray.opacity(0.6))
                                    .padding(.top, 8)
                                    .padding(.leading, 4)
                                    .allowsHitTesting(false)
                            }
                        }
                    }
                }
                
                Section(header: Text("Follow-up")) {
                    DatePicker("Next due date", selection: $nextDueDate, displayedComponents: .date)
                    
                    Toggle("Set reminder", isOn: $reminderSet)
                    
                    Toggle("Follow-up appointment needed", isOn: $followUpRequired)
                    
                    if followUpRequired {
                        DatePicker("Follow-up date", selection: $followUpDate, displayedComponents: .date)
                    }
                }
                
                Section(header: Text("Additional Notes")) {
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $notes)
                            .frame(minHeight: 80)
                            .foregroundColor(.primary)
                            .scrollContentBackground(.hidden)
                        
                        if notes.isEmpty {
                            Text("Any other observations...")
                                .foregroundColor(.gray.opacity(0.6))
                                .padding(.top, 8)
                                .padding(.leading, 4)
                                .allowsHitTesting(false)
                        }
                    }
                }
            }
            .navigationTitle("Log Vaccination")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveVaccinationLog()
                        dismiss()
                    }
                    .disabled(vaccineName.isEmpty)
                }
            }
        }
    }
    
    private func saveVaccinationLog() {
        guard let petIdString = viewModel.pet?.id,
              let petId = UUID(uuidString: petIdString) else {
            return
        }
        
        let log = VaccinationAdministrationLog(
            petId: petIdString,
            vaccinationRecordId: nil,
            vaccineName: vaccineName,
            dateAdministered: Date(),
            administeredBy: administeredBy,
            clinicName: clinicName,
            batchNumber: batchNumber,
            injectionSite: injectionSite,
            nextDueDate: nextDueDate,
            certificateNumber: certificateNumber,
            reaction: reaction,
            reactionNotes: reactionNotes,
            followUpRequired: followUpRequired,
            followUpDate: followUpRequired ? followUpDate : nil,
            reminderSet: reminderSet,
            notes: notes
        )
        
        let activityLog = ActivityLog(
            type: .vaccination,
            timestamp: Date(),
            notes: "\(vaccineName) • \(clinicName)",
            petId: petId,
            vaccinationLogId: log.id
        )
        
        viewModel.activityLog.append(activityLog)
        // TODO: Save detailed vaccination log to Firestore
    }
}
