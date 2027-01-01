import CoreImage.CIFilterBuiltins
import SwiftData
import SwiftUI

/// 招待のリンクから開いたとき
struct ShareSheet: View {
    let code: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ShareScreen(code: code)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                    }
                }
        }
        .tint(Color.primary)
    }
}

/// グループの作成と参加、メンバー、招待
struct ShareScreen: View {
    private enum Start: Equatable { case create, join(String) }

    @Query private var items: [Item]
    @AppStorage(Profile.nameKey) private var name = ""
    @State private var code: String
    /// 入力の途中で欄が消えないように、開いたときに決める
    @State private var asksName: Bool
    @State private var starting: Start?
    @State private var removing: Member?
    @State private var isInviting = false
    @State private var isLeaving = false
    @State private var isWorking = false
    @State private var message: String?
    private let isInvited: Bool

    init(code: String = "") {
        _code = State(initialValue: code)
        _asksName = State(initialValue: (UserDefaults.standard.string(forKey: Profile.nameKey) ?? "").isEmpty)
        isInvited = !code.isEmpty
    }

    private var hasName: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        Form {
            if Share.shared.isOn { group } else { entrance }
        }
        .disabled(isWorking)
        .overlay { if isWorking { ProgressView() } }
        .tint(Color.brand)
        .navigationTitle("共有")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isInviting) { InviteSheet() }
        .alert("今ある項目も共有しますか？", isPresented: $starting.isPresent(), presenting: starting) { start in
            Button("全部共有する") { begin(start, sharesAll: true) }
            Button("自分だけのままにする") { begin(start, sharesAll: false) }
            Button("キャンセル", role: .cancel) {}
        }
        .alert("グループから抜けますか？", isPresented: $isLeaving) {
            Button("抜ける", role: .destructive) { work { try await Share.shared.leave() } }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text(Share.shared.members.count > 1 ? "今ある項目は、このiPhoneにもグループにも残ります。" : "今ある項目は、このiPhoneに残ります。")
        }
        .alert("\(removing?.title ?? "")を外しますか？", isPresented: $removing.isPresent(), presenting: removing) { member in
            Button("外す", role: .destructive) { work { try await Share.shared.remove(member.id) } }
            Button("キャンセル", role: .cancel) {}
        }
        .alert(message ?? "", isPresented: $message.isPresent()) { Button("OK") {} }
    }

    @ViewBuilder private var entrance: some View {
        if asksName {
            Section("名前") { TextField("あなたの名前", text: $name).textContentType(.nickname) }
        }
        if !isInvited {
            Section {
                Button { ask(.create) } label: { FormLabel(title: "グループを作る", icon: "users") }
                    .disabled(!hasName)
            }
        }
        Section("招待コード") {
            TextField("ABCDE-12345", text: $code)
                .font(.body.monospaced())
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .accessibilityLabel("招待コード")
            Button { if let code = Share.code(from: code) { ask(.join(code)) } } label: { FormLabel(title: "参加する", icon: "user-plus") }
                .disabled(!hasName || Share.code(from: code) == nil)
        }
    }

    @ViewBuilder private var group: some View {
        Section("メンバー") {
            ForEach(Share.shared.members) { member in
                HStack(spacing: 12) {
                    Avatar(size: 36, authorID: member.id)
                    Text(member.title)
                    if member.id == Profile.id {
                        Spacer()
                        Text("自分").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                .swipeActions {
                    if member.id != Profile.id {
                        Button { removing = member } label: { Label("外す", image: "q-user-minus") }.tint(.red)
                    }
                }
            }
            Button { isInviting = true } label: { FormLabel(title: "招待する", icon: "user-plus") }
        }
        if let problem = Share.shared.problem {
            Section { Text(problem).font(.footnote).foregroundStyle(.red) }
        }
        Section {
            Button("グループから抜ける", role: .destructive) { isLeaving = true }.tint(.red)
        }
    }

    private func ask(_ start: Start) {
        if items.isEmpty { begin(start, sharesAll: true) } else { starting = start }
    }

    private func begin(_ start: Start, sharesAll: Bool) {
        work {
            switch start {
            case .create: try await Share.shared.create(sharesAll: sharesAll)
            case .join(let code): try await Share.shared.join(code, sharesAll: sharesAll)
            }
        }
    }

    private func work(_ action: @escaping () async throws -> Void) {
        isWorking = true
        Task {
            do { try await action() } catch { message = error.localizedDescription }
            isWorking = false
        }
    }
}

/// QRコード、コード、リンクのどれでも招待できる
struct InviteSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var qr: UIImage?
    @State private var isRenewing = false
    @State private var message: String?

    var body: some View {
        let code = Share.shared.code, url = Share.shared.inviteURL
        NavigationStack {
            VStack(spacing: 22) {
                Group {
                    if let qr { Image(uiImage: qr).interpolation(.none).resizable().scaledToFit() } else { Color.white }
                }
                .frame(width: 200, height: 200)
                .padding(16)
                .background(.white, in: .rect(cornerRadius: 22))
                .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(Color(.separator), lineWidth: 0.5) }
                .accessibilityElement()
                .accessibilityLabel("招待のQRコード")

                Text(verbatim: "\(code.prefix(5))-\(code.suffix(5))")
                    .font(.title2.monospaced().weight(.semibold))
                    .textSelection(.enabled)
                    .accessibilityIdentifier("invite-code")

                ShareLink(item: url, message: Text("Withistで一緒にリストを作ろう")) {
                    HStack(spacing: 8) {
                        QIcon(name: "upload", size: 22)
                        Text("リンクを送る")
                    }
                    .font(.headline)
                    .frame(width: 184, height: 38)
                }
                .buttonStyle(.glassProminent)
                .tint(Color.brandFill)

                TextButton("コードを作り直す", icon: "refresh") { isRenewing = true }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .tint(Color.brand)
            .navigationTitle("招待")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                }
            }
        }
        .tint(Color.primary)
        .presentationDetents([.height(560), .large])
        .presentationBackground(Color(.systemBackground))
        .task(id: url) { qr = Self.qr(url.absoluteString) }
        .alert("コードを作り直しますか？", isPresented: $isRenewing) {
            Button("作り直す") {
                Task { do { try await Share.shared.renewCode() } catch { message = error.localizedDescription } }
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("前の招待は使えなくなります。")
        }
        .alert(message ?? "", isPresented: $message.isPresent()) { Button("OK") {} }
    }

    private static func qr(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage, let image = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: image)
    }
}
