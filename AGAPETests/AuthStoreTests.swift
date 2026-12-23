import XCTest
@testable import AGAPE

/** Accounts against a server that answers what a test tells it to: the codes from the e-mails, and who stays signed in. */
@MainActor
final class AuthStoreTests: XCTestCase {
    private let mail = "someone@example.org"

    private func store(expectedAnswers: [Server.Answer]) throws -> AuthStore {
        Server.answers = expectedAnswers
        Server.asked = []
        let settings = URLSessionConfiguration.ephemeral
        settings.protocolClasses = [Server.self]
        let config = SupabaseConfig(url: try XCTUnwrap(URL(string: "https://project.example.org/")), anonKey: "key")
        let keychain = Keychain(service: "agape.app.auth.test")
        keychain.delete()
        addTeardownBlock { keychain.delete() }
        return AuthStore(config: config, network: URLSession(configuration: settings), keychain: keychain)
    }

    private static func session(expiresIn: Int = 3600, refresh: String = "refresh-1") -> Server.Answer {
        .init(200, #"{"access_token":"access","refresh_token":"\#(refresh)","expires_in":\#(expiresIn),"user":{"id":"u1","email":"someone@example.org"}}"#)
    }

    private func refused(_ work: () async throws -> Void, file: StaticString = #filePath, line: UInt = #line) async -> AuthProblem? {
        do { try await work() } catch { return AuthProblem(error) }
        XCTFail("the server said no, and nothing was thrown", file: file, line: line)
        return nil
    }

    func testANewAccountOpensWithTheCodeFromTheEmail() async throws {
        let auth = try store(expectedAnswers: [.init(200, #"{"id":"u1"}"#), .refused(403, "otp_expired"), Self.session()])
        let needsCode = try await auth.signUp(email: " \(mail)", password: "12345678")
        XCTAssertTrue(needsCode)
        XCTAssertEqual(auth.state, .signedOut)
        let problem = await refused { try await auth.confirmSignUp(email: mail, code: "000000") }
        XCTAssertEqual(problem, .wrongCode)
        try await auth.confirmSignUp(email: mail, code: " 123 456")
        XCTAssertEqual(auth.state, .signedIn(userId: "u1", email: mail, isLocalDev: false))
        XCTAssertEqual(Server.asked.map(\.path), ["POST /auth/v1/signup", "POST /auth/v1/verify", "POST /auth/v1/verify"])
        XCTAssertEqual(Server.asked.last?.body, ["type": "signup", "email": mail, "token": "123456"])
        await auth.signOut()
    }

    func testTheAppOpensOnlyOnceTheNewPasswordIsSet() async throws {
        let auth = try store(expectedAnswers: [.init(200, "{}"), Self.session(), .refused(422, "weak_password"), .init(200, #"{"id":"u1"}"#)])
        try await auth.sendPasswordReset(email: mail)
        let problem = await refused { try await auth.resetPassword(email: mail, code: "123456", newPassword: "password") }
        XCTAssertEqual(problem, .weakPassword)
        XCTAssertEqual(auth.state, .signedOut)
        // The code is used up by now, and still good for another try.
        try await auth.resetPassword(email: mail, code: "123456", newPassword: "a better one")
        XCTAssertTrue(auth.state.isSignedIn)
        XCTAssertEqual(Server.asked.map(\.path), ["POST /auth/v1/recover", "POST /auth/v1/verify", "PUT /auth/v1/user", "PUT /auth/v1/user"])
        XCTAssertEqual(Server.asked.last?.bearer, "access")
        await auth.signOut()
    }

    func testTheOldPasswordChosenAgainIsSetToo() async throws {
        let auth = try store(expectedAnswers: [Self.session(), .refused(422, "same_password")])
        try await auth.resetPassword(email: mail, code: "123456", newPassword: "12345678")
        XCTAssertTrue(auth.state.isSignedIn)
        await auth.signOut()
    }

    func testAServerThatIsDownSignsNobodyOutAndAnEndedSessionDoes() async throws {
        let auth = try store(expectedAnswers: [Self.session(expiresIn: -10), .offline, .init(503, "busy"), .refused(400, "refresh_token_not_found")])
        try await auth.signIn(email: mail, password: "12345678")
        for _ in 0..<2 {
            let problem = await refused { _ = try await auth.accessToken() }
            XCTAssertEqual(problem, .other)
            XCTAssertTrue(auth.state.isSignedIn)
        }
        let token = try await auth.accessToken()
        XCTAssertNil(token)
        XCTAssertEqual(auth.state, .signedOut)
    }

    func testASessionIsRenewedOnlyOnceAtATime() async throws {
        let auth = try store(expectedAnswers: [Self.session(expiresIn: -10), Self.session(refresh: "refresh-2")])
        try await auth.signIn(email: mail, password: "12345678")
        async let one = auth.accessToken()
        async let two = auth.accessToken()
        let tokens = try await [one, two]
        XCTAssertEqual(tokens, ["access", "access"])
        XCTAssertEqual(Server.asked.count, 2)
        await auth.signOut()
    }

    func testAnAccountIsOnlyGoneOnceTheServerSaysSo() async throws {
        let auth = try store(expectedAnswers: [Self.session(), .init(500, "{}"), .init(204, "")])
        try await auth.signIn(email: mail, password: "12345678")
        let problem = await refused { try await auth.deleteAccount() }
        XCTAssertEqual(problem, .other)
        XCTAssertTrue(auth.state.isSignedIn)
        try await auth.deleteAccount()
        XCTAssertEqual(auth.state, .signedOut)
        XCTAssertEqual(Server.asked.last?.path, "POST /rest/v1/rpc/delete_my_account")
    }

    func testSigningOutWorksWithoutAConnectionAndLeavesOtherPhonesAlone() async throws {
        let auth = try store(expectedAnswers: [Self.session(), .offline])
        try await auth.signIn(email: mail, password: "12345678")
        await auth.signOut()
        XCTAssertEqual(auth.state, .signedOut)
        XCTAssertEqual(Server.asked.last?.path, "POST /auth/v1/logout?scope=local")
    }

    func testTurningBackOnGooglesPageIsNotAnError() async throws {
        let auth = try store(expectedAnswers: [])
        try await auth.completeGoogleSignIn(XCTUnwrap(URL(string: "agape://auth-callback?error=access_denied&error_description=denied")))
        XCTAssertEqual(auth.state, .signedOut)
        let problem = await refused {
            try await auth.completeGoogleSignIn(XCTUnwrap(URL(string: "agape://auth-callback#error=server_error&error_code=over_request_rate_limit")))
        }
        XCTAssertEqual(problem, .tooManyTries)
    }

    /** Everything goes over a secure connection: the app asks iOS for no exception. */
    func testNothingIsSentUnencrypted() {
        XCTAssertNil(Bundle.main.object(forInfoDictionaryKey: "NSAppTransportSecurity"))
    }
}

/** Gives the answers a test has put ready, one for each request, and keeps what was asked. */
private final class Server: URLProtocol {
    struct Answer {
        /** 0 when there is no connection. */
        let status: Int
        let json: String

        init(_ status: Int, _ json: String) {
            self.status = status
            self.json = json
        }

        static let offline = Answer(0, "")
        static func refused(_ status: Int, _ code: String) -> Answer { Answer(status, #"{"code":\#(status),"error_code":"\#(code)","msg":"no"}"#) }
    }

    struct Question {
        let path: String
        let body: [String: String]
        let bearer: String?
    }

    static var answers: [Answer] = []
    static var asked: [Question] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, !Self.answers.isEmpty else { return fail(.badServerResponse) }
        let query = url.query.map { "?\($0)" } ?? ""
        Self.asked.append(Question(path: "\(request.httpMethod ?? "") \(url.path)\(query)", body: body,
                                   bearer: request.value(forHTTPHeaderField: "Authorization")?.replacingOccurrences(of: "Bearer ", with: "")))
        let answer = Self.answers.removeFirst()
        guard answer.status > 0, let response = HTTPURLResponse(url: url, statusCode: answer.status, httpVersion: nil, headerFields: nil)
        else { return fail(.notConnectedToInternet) }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(answer.json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private func fail(_ code: URLError.Code) { client?.urlProtocol(self, didFailWithError: URLError(code)) }

    private var body: [String: String] {
        (try? JSONDecoder().decode([String: String].self, from: request.httpBody ?? streamed)) ?? [:]
    }

    /** On an iPhone, URLSession hands the body over as a stream. */
    private var streamed: Data {
        var data = Data()
        guard let stream = request.httpBodyStream else { return data }
        stream.open()
        defer { stream.close() }
        var piece = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = stream.read(&piece, maxLength: piece.count)
            if count <= 0 { break }
            data.append(contentsOf: piece[0..<count])
        }
        return data
    }
}
