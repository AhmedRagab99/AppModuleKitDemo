import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 3: add a card.
struct AddCardView: View {
    @EnvironmentObject private var router: Router
    @State private var holder = ""
    @State private var number = ""
    @State private var expiry = ""
    @State private var errorMessage: String?
    @State private var isSaving = false

    let dependencies: PaymentDependencies

    var body: some View {
        Form {
            Section("Card") {
                TextField("Name on card", text: $holder)
                TextField("Card number", text: $number)
                    .monospacedDigit()
                    .numberPadStyle()
                TextField("Expiry (MM/YY)", text: $expiry)
                    .numberPadStyle()
            }
            if let errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                }
            }
            Section {
                Button {
                    Task { await save() }
                } label: {
                    HStack {
                        Spacer()
                        if isSaving { ProgressView() } else { Text("Save card").bold() }
                        Spacer()
                    }
                }
                .disabled(holder.isEmpty || number.isEmpty || expiry.isEmpty || isSaving)
            } footer: {
                Text("Demo only: try 4111 1111 1111 1111 and 12/30.")
            }
        }
        .formStyle(.grouped)
        .moduleInlineNavigationTitle("Add card")
        .task { dependencies.resolver.trackScreen("Payment.AddCard") }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            _ = try await dependencies.service.addCard(holder: holder, number: number, expiry: expiry)
            dependencies.resolver.track("payment.cardAdded")
            router.pop()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private extension View {
    func numberPadStyle() -> some View {
        #if os(iOS)
        keyboardType(.numbersAndPunctuation)
        #else
        self
        #endif
    }
}
