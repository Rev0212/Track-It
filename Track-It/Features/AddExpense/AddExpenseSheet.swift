import SwiftUI
import CoreData
import Combine

struct AddExpenseSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    @Environment(\.managedObjectContext) private var viewContext
    @StateObject private var viewModel = AddExpenseViewModel()
    @StateObject private var speechRecognizer = SpeechRecognizerManager()
    @State private var date: Date = .now
    @FocusState private var isAmountFocused: Bool
    @State private var didAutoStartVoice = false
    @State private var lastTranscriptUpdatedAt: Date?
    @State private var lastHandledTranscriptNormalized: String = ""

    let onSave: (Double, String, String, Date) -> Void

    private var categoryOptions: [CategoryOption] {
        CategoryCatalog.allOptions(for: appState.activeProfileId)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Quick Log")
                                .font(.title2.bold())
                            Text("Voice-first expense capture")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 8) {
                            Picker("Mode", selection: Binding(
                                get: { viewModel.isVoiceModeEnabled },
                                set: { newValue in
                                    viewModel.isVoiceModeEnabled = newValue
                                    handleModeSwitch(isVoiceEnabled: newValue)
                                }
                            )) {
                                Text("Voice").tag(true)
                                Text("Manual").tag(false)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 170)

                            if viewModel.isVoiceModeEnabled, !speechRecognizer.isRecording {
                                Button {
                                    restartVoiceCapture()
                                } label: {
                                    Label("Restart", systemImage: "arrow.clockwise.circle")
                                        .font(.caption)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Amount")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            
                            HStack(spacing: 8) {
                                Text("₹")
                                    .font(.system(size: 34, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)
                                
                                TextField("0.00", text: $viewModel.amountText)
                                    .focused($isAmountFocused)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 34, weight: .bold, design: .rounded))
                            }
                        }
                        .padding(14)
                        .background(.thinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Description")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            
                            TextField("Optional for faster logging", text: $viewModel.descriptionText)
                                .onChange(of: viewModel.descriptionText) { _, _ in
                                    autoCategorizeUsingLearning()
                                }
                        }
                        .padding(12)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Category")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
                            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                                ForEach(categoryOptions) { category in
                                    Button {
                                        viewModel.selectedCategoryRaw = category.rawValue
                                    } label: {
                                        HStack(spacing: 8) {
                                            Image(systemName: category.systemImage)
                                                .font(.subheadline)
                                            Text(category.displayName)
                                                .font(.subheadline)
                                                .lineLimit(1)
                                            Spacer(minLength: 0)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 10)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(
                                            viewModel.selectedCategoryRaw == category.rawValue
                                            ? CategoryCatalog.tintColor(for: category.rawValue).opacity(0.22)
                                            : Color(.secondarySystemBackground)
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        
                        if let validationMessage = viewModel.validationMessage {
                            Text(validationMessage)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                }
                .padding(16)
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    saveExpense()
                } label: {
                    Label("Save Expense", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
            }
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                viewModel.allowsFlexibleCategories = appState.allowsFlexibleCategories
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    isAmountFocused = true
                }
                autoStartVoiceIfNeeded()
            }
            .onChange(of: appState.allowsFlexibleCategories) { _, newValue in
                viewModel.allowsFlexibleCategories = newValue
            }
            .onChange(of: viewModel.isVoiceModeEnabled) { _, isVoiceEnabled in
                if isVoiceEnabled {
                    autoStartVoiceIfNeeded()
                } else if speechRecognizer.isRecording {
                    speechRecognizer.stopRecording()
                }
            }
            .onReceive(speechRecognizer.$transcript.removeDuplicates()) { transcript in
                guard viewModel.isVoiceModeEnabled else { return }
                let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }

                let normalized = trimmed.lowercased()
                guard normalized != lastHandledTranscriptNormalized else { return }
                lastHandledTranscriptNormalized = normalized

                lastTranscriptUpdatedAt = Date()
                print("[Voice][Transcript] \(transcript)")

                viewModel.voicePhrase = transcript
                parseVoicePhrase()
            }
            .onChange(of: speechRecognizer.isRecording) { _, isRecording in
                print("[Voice][State] isRecording=\(isRecording)")
            }
            .onChange(of: speechRecognizer.errorMessage) { _, message in
                if let message {
                    print("[Voice][Error] \(message)")
                }
            }
        }

    private func parseVoicePhrase() {
        Task {
            await viewModel.parseVoicePhrase(with: nil, candidateCategories: categoryOptions)

            let parsedDescription = viewModel.descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !parsedDescription.isEmpty else { return }

            let learned = fetchLearnedCategoryRaw(for: parsedDescription)
            await viewModel.autoCategorize(with: learned, candidateCategories: categoryOptions)
        }
    }

    private func autoCategorizeUsingLearning() {
        let currentDescription = viewModel.descriptionText
        Task {
            let learned = fetchLearnedCategoryRaw(for: currentDescription)
            await viewModel.autoCategorize(with: learned, candidateCategories: categoryOptions)
        }
    }

    private func fetchLearnedCategoryRaw(for text: String) -> String? {
        guard let userId = appState.activeProfileId else { return nil }
        return try? DataRepository.learnedCategoryRaw(for: text, userId: userId, in: viewContext)
    }

    private func saveExpense() {
        guard viewModel.validate() else { return }
        guard let amount = viewModel.parsedAmount else { return }

        let cleanedDescription = viewModel.descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalDescription = cleanedDescription.isEmpty
            ? CategoryCatalog.displayName(for: viewModel.selectedCategoryRaw, profileId: appState.activeProfileId)
            : cleanedDescription

        if let userId = appState.activeProfileId, !cleanedDescription.isEmpty {
            try? DataRepository.saveCategoryLearningRaw(
                keyword: cleanedDescription,
                categoryRaw: viewModel.selectedCategoryRaw,
                userId: userId,
                in: viewContext
            )
        }

        onSave(NSDecimalNumber(decimal: amount).doubleValue, finalDescription, viewModel.selectedCategoryRaw, date)
        dismiss()
    }

    private func toggleRecording() {
        if speechRecognizer.isRecording {
            speechRecognizer.stopRecording()
            return
        }

        Task {
            let canRecord = await speechRecognizer.requestPermissionsIfNeeded()
            guard canRecord else { return }
            speechRecognizer.startRecording()
        }
    }

    private func autoStartVoiceIfNeeded() {
        guard viewModel.isVoiceModeEnabled else { return }
        guard !didAutoStartVoice else { return }
        didAutoStartVoice = true

        Task {
            let canRecord = await speechRecognizer.requestPermissionsIfNeeded()
            guard canRecord else { return }
            if !speechRecognizer.isRecording {
                speechRecognizer.startRecording()
            }
        }
    }

    private func restartVoiceCapture() {
        if speechRecognizer.isRecording {
            speechRecognizer.stopRecording()
        }

        speechRecognizer.clearTranscript()
        lastHandledTranscriptNormalized = ""
        lastTranscriptUpdatedAt = nil

        Task {
            let canRecord = await speechRecognizer.requestPermissionsIfNeeded()
            guard canRecord else { return }
            if !speechRecognizer.isRecording {
                speechRecognizer.startRecording()
            }
        }
    }

    private func handleModeSwitch(isVoiceEnabled: Bool) {
        clearEntryForModeSwitch()

        if isVoiceEnabled {
            didAutoStartVoice = false
            autoStartVoiceIfNeeded()
        } else {
            if speechRecognizer.isRecording {
                speechRecognizer.stopRecording()
            }
            speechRecognizer.clearTranscript()
            lastHandledTranscriptNormalized = ""
            lastTranscriptUpdatedAt = nil
        }
    }

    private func clearEntryForModeSwitch() {
        viewModel.resetEntry()
        date = .now

        if speechRecognizer.isRecording {
            speechRecognizer.stopRecording()
        }
        speechRecognizer.clearTranscript()
        lastHandledTranscriptNormalized = ""
        lastTranscriptUpdatedAt = nil
    }
}
