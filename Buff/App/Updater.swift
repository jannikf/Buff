import AppKit
import Security

/// Self-updater backed by GitHub Releases, the same as in Blink and Legroom.
///
/// Checks the latest release of the repository once a day, and if it's newer, offers to install
/// it. The downloaded app is only installed if it is signed with Buff's Developer ID and
/// notarized by Apple. That's the identity every release uses, so the Accessibility permission
/// carries over to the new version.
@MainActor
final class Updater {
    static let shared = Updater()

    enum Key {
        static let automatic = "automaticallyCheckForUpdates"
        static let lastCheck = "lastUpdateCheck"
        static let skipped = "skippedUpdateVersion"
        /// Hidden, for testing the updater end to end: check at launch and install without asking.
        static let withoutPrompt = "updaterInstallWithoutPrompt"
    }

    nonisolated private static let teamID = "37GC6X887W"
    private static let latestRelease = URL(string: "https://api.github.com/repos/jannikf/Buff/releases/latest")!
    private static let checkInterval: TimeInterval = 24 * 60 * 60

    /// Only a Developer ID build of Buff from our team, notarized by Apple, is accepted.
    nonisolated private static let requirement = """
        anchor apple generic and identifier "dev.buff.Buff" \
        and certificate leaf[subject.OU] = "\(teamID)" \
        and certificate 1[field.1.2.840.113635.100.6.2.6] exists \
        and certificate leaf[field.1.2.840.113635.100.6.1.13] exists \
        and notarized
        """

    struct Release: Equatable {
        let version: String
        let notes: String
        let page: URL
        let zip: URL
    }

    enum UpdateError: LocalizedError {
        case message(String)
        var errorDescription: String? { if case .message(let m) = self { return m }; return nil }
    }

    private var isBusy = false
    private var timer: Timer?
    private let defaults = UserDefaults.standard

    /// "Buff", or "Buff Dev" for a test build.
    nonisolated static var appName: String { Bundle.main.infoDictionary?["CFBundleName"] as? String ?? "Buff" }
    var currentVersion: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0" }

    // MARK: Scheduling

    func start() {
        // Debug builds aren't replaced by the published release behind your back.
        #if !DEBUG
        timer = Timer.scheduledTimer(withTimeInterval: 60 * 60, repeats: true) { _ in
            MainActor.assumeIsolated { Updater.shared.checkIfDue() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { self.checkIfDue() }
        #endif
    }

    private func checkIfDue() {
        guard defaults.object(forKey: Key.automatic) as? Bool ?? true else { return }
        let last = defaults.object(forKey: Key.lastCheck) as? Date ?? .distantPast
        guard Date().timeIntervalSince(last) >= Self.checkInterval || defaults.bool(forKey: Key.withoutPrompt) else { return }
        check(userInitiated: false)
    }

    // MARK: Check

    func check(userInitiated: Bool) {
        guard !isBusy else { return }
        isBusy = true
        #if DEBUG
        // An update would put the released Buff in this copy's place.
        Task {
            defer { isBusy = false }
            await showAlert("Buff Dev doesn’t update itself", "This is a test build. Build it again to get the latest changes.")
        }
        #else
        Task {
            defer { isBusy = false }
            // Once someone has asked for a check or an install, they hear about what goes wrong.
            var reportsErrors = userInitiated
            do {
                let release = try await fetchLatestRelease()
                defaults.set(Date(), forKey: Key.lastCheck)
                guard Self.isVersion(release.version, newerThan: currentVersion) else {
                    if userInitiated {
                        await showAlert("Buff is up to date", "You have the latest version, \(currentVersion).")
                    }
                    return
                }
                if !userInitiated, defaults.string(forKey: Key.skipped) == release.version { return }

                if !defaults.bool(forKey: Key.withoutPrompt) {
                    switch await askToInstall(release, allowSkip: !userInitiated) {
                    case .alertFirstButtonReturn: break
                    case .alertThirdButtonReturn:
                        defaults.set(release.version, forKey: Key.skipped)
                        return
                    default: return
                    }
                    reportsErrors = true
                }
                try await install(release)
            } catch {
                if reportsErrors { await showAlert("Couldn’t update Buff", error.localizedDescription) }
            }
        }
        #endif
    }

    private func fetchLatestRelease() async throws -> Release {
        var request = URLRequest(url: Self.latestRelease)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Buff/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw UpdateError.message("No response from GitHub.") }
        if http.statusCode == 404 { throw UpdateError.message("No releases have been published yet.") }
        guard http.statusCode == 200 else { throw UpdateError.message("GitHub answered with status \(http.statusCode).") }
        return try Self.release(from: data)
    }

    nonisolated static func release(from data: Data) throws -> Release {
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        struct Response: Decodable { let tag_name: String; let body: String?; let html_url: URL; let assets: [Asset] }
        let r = try JSONDecoder().decode(Response.self, from: data)
        let version = r.tag_name.hasPrefix("v") ? String(r.tag_name.dropFirst()) : r.tag_name
        guard let zip = r.assets.first(where: { $0.name.hasSuffix(".zip") })?.browser_download_url else {
            throw UpdateError.message("Release \(version) has no app download.")
        }
        return Release(version: version, notes: r.body ?? "", page: r.html_url, zip: zip)
    }

    nonisolated static func isVersion(_ a: String, newerThan b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0, y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    // MARK: Install

    private func install(_ release: Release) async throws {
        let target = Bundle.main.bundleURL
        if target.path.contains("/AppTranslocation/") {
            throw UpdateError.message("Move Buff to your Applications folder first, then open it from there.")
        }
        let parent = target.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: parent.path) else {
            NSWorkspace.shared.open(release.page)
            throw UpdateError.message("Buff can’t write to \(parent.path). Download version \(release.version) from the page that just opened.")
        }

        // A staging folder on the same volume as the app, so the final swap is a rename.
        let staging = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                  appropriateFor: target, create: true)
        defer { try? FileManager.default.removeItem(at: staging) }

        let (downloaded, response) = try await URLSession.shared.download(from: release.zip)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.message("The download failed.") }
        let zip = staging.appendingPathComponent("Buff.zip")
        try FileManager.default.moveItem(at: downloaded, to: zip)

        let newApp = try await Task.detached(priority: .userInitiated) { () throws -> URL in
            try Self.unpack(zip, into: staging)
            let app = staging.appendingPathComponent("Buff.app")
            try Self.verify(app)
            return app
        }.value

        let newVersion = Bundle(url: newApp)?.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        guard Self.isVersion(newVersion, newerThan: currentVersion) else {
            throw UpdateError.message("The download is version \(newVersion), not newer than \(currentVersion).")
        }

        _ = try FileManager.default.replaceItemAt(target, withItemAt: newApp)
        relaunch(target)
    }

    /// Checks the code signature against `requirement`. Throws with the reason if it fails.
    nonisolated private static func verify(_ app: URL) throws {
        var code: SecStaticCode?
        var req: SecRequirement?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code else {
            throw UpdateError.message("The downloaded app is damaged.")
        }
        guard SecRequirementCreateWithString(requirement as CFString, [], &req) == errSecSuccess, let req else {
            throw UpdateError.message("Internal error: invalid signature requirement.")
        }
        var cfError: Unmanaged<CFError>?
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        let status = SecStaticCodeCheckValidityWithErrors(code, flags, req, &cfError)
        guard status == errSecSuccess else {
            let reason = (cfError?.takeRetainedValue()).map { CFErrorCopyDescription($0) as String } ?? "error \(status)"
            throw UpdateError.message("The download isn't signed and notarized by Buff’s developer, so it wasn't installed (\(reason)).")
        }
    }

    nonisolated private static func unpack(_ zip: URL, into folder: URL) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        p.arguments = ["-x", "-k", zip.path, folder.path]
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw UpdateError.message("Couldn’t unpack the download.") }
    }

    /// Waits for this process to exit, then opens the new app.
    private func relaunch(_ app: URL) {
        let script = "while /bin/kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do /bin/sleep 0.2; done; /usr/bin/open \"$0\""
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", script, app.path]
        try? p.run()
        // From a run-loop timer rather than a main-queue block, which would keep the queue busy while quitting.
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { _ in
            MainActor.assumeIsolated { NSApp.terminate(nil) }
        }
    }

    // MARK: Alerts

    private func askToInstall(_ release: Release, allowSkip: Bool) async -> NSApplication.ModalResponse {
        let notes = release.notes
            .replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return await runModal { alert in
            alert.messageText = "Buff \(release.version) is available"
            alert.informativeText = "You have version \(self.currentVersion). Buff will restart to finish the update."
            alert.addButton(withTitle: "Install and Restart")
            alert.addButton(withTitle: "Later")
            if allowSkip { alert.addButton(withTitle: "Skip This Version") }
            guard !notes.isEmpty else { return }
            let scroll = NSTextView.scrollableTextView()
            scroll.frame = NSRect(x: 0, y: 0, width: 380, height: 150)
            scroll.borderType = .bezelBorder
            if let text = scroll.documentView as? NSTextView {
                text.isEditable = false
                text.font = .systemFont(ofSize: 12)
                text.textContainerInset = NSSize(width: 4, height: 6)
                text.string = notes
            }
            alert.accessoryView = scroll
        }
    }

    private func showAlert(_ title: String, _ text: String) async {
        _ = await runModal { alert in
            alert.messageText = title
            alert.informativeText = text
        }
    }

    /// Runs an alert from the run loop rather than inside a Task: a modal loop there would stop the
    /// main queue from draining (no hotkeys) until it's dismissed.
    private func runModal(_ configure: @escaping (NSAlert) -> Void) async -> NSApplication.ModalResponse {
        await withCheckedContinuation { continuation in
            RunLoop.main.perform(inModes: [.default]) {
                MainActor.assumeIsolated {
                    let alert = NSAlert()
                    configure(alert)
                    NSApp.activate()
                    continuation.resume(returning: alert.runModal())
                }
            }
        }
    }
}
