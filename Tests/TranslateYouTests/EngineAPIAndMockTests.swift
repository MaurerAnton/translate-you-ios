// SPDX-License-Identifier: GPL-3.0-only

import XCTest
@testable import TranslateYouCore

final class MockURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = MockURLProtocol.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    static func makeTransport() -> EngineTransport {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        let session = URLSession(configuration: config)
        return EngineTransport(session: session)
    }
}

enum TestRequestHelper {
    static func bodyString(from request: URLRequest) -> String {
        if let httpBody = request.httpBody {
            return String(data: httpBody, encoding: .utf8) ?? ""
        }
        if let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var data = Data()
            let bufferSize = 4096
            var buffer = [UInt8](repeating: 0, count: bufferSize)
            while stream.hasBytesAvailable {
                let read = stream.read(&buffer, maxLength: bufferSize)
                if read <= 0 { break }
                data.append(buffer, count: read)
            }
            return String(data: data, encoding: .utf8) ?? ""
        }
        return ""
    }

    static func ok(_ json: String, url: URL = URL(string: "https://example.com/")!) -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        return (response, Data(json.utf8))
    }

    static func status(_ code: Int, body: String = "", url: URL = URL(string: "https://example.com/")!) -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: nil)!
        return (response, Data(body.utf8))
    }
}

final class EngineAPIAndMockTests: XCTestCase {
    private var prefs: PreferencesStore!
    private var transport: EngineTransport!

    override func setUp() {
        super.setUp()
        prefs = PreferencesStore.makeEphemeral()
        transport = MockURLProtocol.makeTransport()
        MockURLProtocol.requestHandler = nil
    }

    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        prefs = nil
        transport = nil
        super.tearDown()
    }

    func testEngineRegistryContainsAll19UpstreamEngines() {
        let engines = EngineRegistry.makeAllEngines(settingsProvider: prefs, transport: transport)
        XCTAssertEqual(engines.count, 19)
        XCTAssertEqual(engines.map(\.name), EngineRegistry.makeAllEngineNames())
        XCTAssertEqual(engines.first?.name, "Mozhi")
        XCTAssertEqual(EngineRegistry.makeMockEngines(settingsProvider: prefs, transport: transport).count, 3)
    }

    func testMozhiEngineTranslateLanguagesAndAudio() async throws {
        let engine = MozhiEngine(settingsProvider: prefs, transport: transport)
        prefs.setSelectedModel("libre", engineName: engine.name)
        engine.createOrRecreate()

        var capturedPath = ""
        var capturedBody = ""
        MockURLProtocol.requestHandler = { req in
            capturedPath = req.url?.path ?? ""
            capturedBody = TestRequestHelper.bodyString(from: req)
            let json = """
            {
              "detected": "en",
              "translated-text": "Hallo Welt",
              "source_transliteration": "hello",
              "target_transliteration": "Direction 'de' is not supported",
              "target_synonyms": ["Hallo", "Welt"],
              "word_choices": [
                {
                  "definition": "A greeting",
                  "example": "hello world",
                  "word": "hello",
                  "examples_source": ["<b>Hello</b> there"],
                  "examples_target": ["Hallo dort"]
                }
              ]
            }
            """
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let result = try await engine.translate(query: "hello world", source: "en", target: "de")
        XCTAssertEqual(capturedPath, "/api/translate/")
        XCTAssertTrue(capturedBody.contains("name=\"engine\"\r\n\r\nlibre"))
        XCTAssertTrue(capturedBody.contains("name=\"from\"\r\n\r\nen"))
        XCTAssertTrue(capturedBody.contains("name=\"to\"\r\n\r\nde"))
        XCTAssertEqual(result.translatedText, "Hallo Welt")
        XCTAssertEqual(result.detectedLanguage, "en")
        XCTAssertEqual(result.transliterations, ["hello"])
        XCTAssertEqual(result.similar, ["Hallo", "Welt"])
        XCTAssertEqual(result.definitions?.first?.definition, "A greeting")
        XCTAssertEqual(result.examples, ["bHello there", "Hallo dort"])

        MockURLProtocol.requestHandler = { req in
            let list = """[{"Id":"en","Name":"English"},{"Id":"de","Name":"German"}]"""
            return TestRequestHelper.ok(list, url: req.url!)
        }
        let languages = try await engine.getLanguages()
        XCTAssertEqual(languages, [Language(code: "en", name: "English"), Language(code: "de", name: "German")])

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("{\"audio\":\"ok\"}", url: req.url!)
        }
        let audio = try await engine.getAudioFile(lang: "en", query: "hi")
        XCTAssertNotNil(audio)
    }

    func testLibreTranslateEngine() async throws {
        let engine = LibreTranslateEngine(settingsProvider: prefs, transport: transport)
        prefs.setApiUrl("https://lt.example.org", engineName: engine.name)
        prefs.setApiKey("secret-key", engineName: engine.name)
        engine.createOrRecreate()

        var capturedURL: URL?
        MockURLProtocol.requestHandler = { req in
            capturedURL = req.url
            let json = """
            {
              "translatedText": "Bonjour",
              "detectedLanguage": {"language": "en"},
              "alternatives": ["Salut", "Bonsoir"]
            }
            """
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let res = try await engine.translate(query: "Hello", source: nil, target: "fr")
        XCTAssertEqual(capturedURL?.host, "lt.example.org")
        XCTAssertEqual(capturedURL?.path, "/translate")
        let items = URLComponents(url: capturedURL!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertTrue(items.contains(URLQueryItem(name: "q", value: "Hello")))
        XCTAssertTrue(items.contains(URLQueryItem(name: "source", value: "auto")))
        XCTAssertTrue(items.contains(URLQueryItem(name: "target", value: "fr")))
        XCTAssertTrue(items.contains(URLQueryItem(name: "api_key", value: "secret-key")))
        XCTAssertTrue(items.contains(URLQueryItem(name: "alternatives", value: "3")))
        XCTAssertEqual(res.translatedText, "Bonjour")
        XCTAssertEqual(res.detectedLanguage, "en")
        XCTAssertEqual(res.alternativeTranslations, ["Salut", "Bonsoir"])

        MockURLProtocol.requestHandler = { req in
            let json = """[{"code":"en","name":"English","targets":["de"]},{"code":"de","name":"German","targets":["en"]}]"""
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let langs = try await engine.getLanguages()
        XCTAssertEqual(langs.count, 2)
    }

    func testLingvaEngine() async throws {
        let engine = LingvaEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        var capturedPath = ""
        MockURLProtocol.requestHandler = { req in
            capturedPath = req.url?.path ?? ""
            let json = """
            {
              "translation": "Guten Morgen",
              "info": {
                "detectedSource": "en",
                "pronunciation": {"query": "mor-gen"},
                "definitions": [{"type": "noun", "list": [{"definition": "early day", "example": "good morning", "synonyms": ["dawn"]}]}],
                "similar": ["Frühe"],
                "examples": ["Ein Beispiel"]
              }
            }
            """
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let result = try await engine.translate(query: "good/morning", source: nil, target: "de")
        XCTAssertEqual(capturedPath, "/api/v1/auto/de/goodmorning")
        XCTAssertEqual(result.translatedText, "Guten Morgen")
        XCTAssertEqual(result.detectedLanguage, "en")
        XCTAssertEqual(result.transliterations, ["mor-gen"])
        XCTAssertEqual(result.definitions?.first?.synonym, "dawn")
        XCTAssertEqual(result.similar, ["Frühe"])
        XCTAssertEqual(result.examples, ["Ein Beispiel"])

        MockURLProtocol.requestHandler = { req in
            let json = """{"languages":[{"code":"auto","name":"Auto"},{"code":"en","name":"English"},{"code":"de","name":"German"}]}"""
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let langs = try await engine.getLanguages()
        XCTAssertEqual(langs.map(\.code), ["en", "de"])

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("{\"audio\":[65,66,67,255]}", url: req.url!)
        }
        let bytes = try await engine.getAudioFile(lang: "en", query: "hi")
        XCTAssertEqual(bytes, Data([65, 66, 67, 255]))
    }

    func testDeeplAuthenticatedEngines() async throws {
        let free = DeeplAuthenticatedFreeApiEngine(settingsProvider: prefs, transport: transport)
        let paid = DeeplAuthenticatedPaidApiEngine(settingsProvider: prefs, transport: transport)
        XCTAssertEqual(free.defaultUrl, "https://api-free.deepl.com/")
        XCTAssertEqual(paid.defaultUrl, "https://api.deepl.com/")

        do {
            _ = try await free.translate(query: "hi", source: "en", target: "de")
            XCTFail("Expected missingApiKey error")
        } catch let error as TranslationEngineError {
            XCTAssertEqual(error, .missingApiKey)
        }

        prefs.setApiKey("my-deepl-key", engineName: free.name)
        free.createOrRecreate()
        paid.createOrRecreate()

        var capturedAuth = ""
        MockURLProtocol.requestHandler = { req in
            capturedAuth = req.value(forHTTPHeaderField: "Authorization") ?? ""
            return TestRequestHelper.ok("{\"translations\":[{\"detected_source_language\":\"EN\",\"text\":\"Hallo\"}]}", url: req.url!)
        }
        let result = try await free.translate(query: "hello", source: "en", target: "de")
        XCTAssertEqual(capturedAuth, "DeepL-Auth-Key my-deepl-key")
        XCTAssertEqual(result.translatedText, "Hallo")
        XCTAssertEqual(result.detectedLanguage, "EN")

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("{\"translations\":[{\"detected_source_language\":\"EN\",\"text\":\"Hallo\"}]}", url: req.url!)
        }
        let paidRes = try await paid.translate(query: "hello", source: nil, target: "de")
        XCTAssertEqual(paidRes.translatedText, "Hallo")

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("[{\"language\":\"EN\",\"name\":\"English\"},{\"language\":\"DE\",\"name\":\"German\"}]", url: req.url!)
        }
        let langs = try await free.getLanguages()
        XCTAssertEqual(langs.map(\.code), ["en", "de"])
    }

    func testDeeplBrowserEngine() async throws {
        let engine = DeeplBrowserEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        let langs = try await engine.getLanguages()
        XCTAssertEqual(langs.count, 30)
        XCTAssertTrue(langs.contains(Language(code: "en", name: "English")))

        var capturedBody = ""
        var capturedAuth = ""
        MockURLProtocol.requestHandler = { req in
            capturedBody = TestRequestHelper.bodyString(from: req)
            capturedAuth = req.value(forHTTPHeaderField: "Authorization") ?? ""
            return TestRequestHelper.ok("{\"translations\":[{\"detected_source_language\":\"EN\",\"text\":\"Hallo\"}]}", url: req.url!)
        }
        let result = try await engine.translate(query: "Hello", source: nil, target: "en")
        XCTAssertEqual(capturedAuth, "None")
        XCTAssertTrue(capturedBody.contains("\"target_lang\":\"en-US\""))
        XCTAssertFalse(capturedBody.contains("source_lang"))
        XCTAssertEqual(result.translatedText, "Hallo")
        XCTAssertEqual(result.detectedLanguage, "en")
    }

    func testKagiEngine() async throws {
        let engine = KagiEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()
        XCTAssertEqual(engine.supportedModels.count, 4)

        do {
            _ = try await engine.translate(query: "cat", source: "en", target: "de")
            XCTFail("Expected missing api key")
        } catch let error as TranslationEngineError {
            XCTAssertEqual(error, .missingApiKey)
        }

        prefs.setApiKey("kagi-token", engineName: engine.name)
        prefs.setSelectedModel("Best model with definitions", engineName: engine.name)
        engine.createOrRecreate()

        var capturedBody = ""
        MockURLProtocol.requestHandler = { req in
            capturedBody = TestRequestHelper.bodyString(from: req)
            let json = """
            {
              "translation": "Katze",
              "detected_language": {"iso": "en", "label": "English"},
              "definition": {
                "word": "cat",
                "language": "en",
                "primary_meaning": {"definition": "feline pet", "part_of_speech": ["noun"], "synonyms": ["feline", "kitty"]},
                "secondary_meanings": [{"definition": "a malicious woman", "part_of_speech": ["noun"], "synonyms": ["kitty", "spite"]}],
                "examples": ["The cat sleeps."]
              }
            }
            """
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let result = try await engine.translate(query: "cat", source: "en", target: "de")
        XCTAssertTrue(capturedBody.contains("\"model\":\"best\""))
        XCTAssertTrue(capturedBody.contains("\"skip_definition\":false"))
        XCTAssertEqual(result.translatedText, "Katze")
        XCTAssertEqual(result.detectedLanguage, "en")
        XCTAssertEqual(result.definitions?.count, 2)
        XCTAssertEqual(result.examples, ["The cat sleeps."])
        XCTAssertEqual(Set(result.similar ?? []), Set(["feline", "kitty", "spite"]))

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("[{\"language\":\"EN\",\"name\":\"English\",\"supports_formality\":false}]", url: req.url!)
        }
        let langs = try await engine.getLanguages()
        XCTAssertEqual(langs, [Language(code: "en", name: "English")])
    }

    func testMyMemoryEngine() async throws {
        let engine = MyMemoryEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        let langs = try await engine.getLanguages()
        XCTAssertTrue(langs.count >= 90)
        XCTAssertTrue(langs.contains(Language(code: "en", name: "English")))
        XCTAssertTrue(langs.contains(Language(code: "ru", name: "Russian")))

        var capturedQuery = ""
        MockURLProtocol.requestHandler = { req in
            capturedQuery = req.url?.query?.removingPercentEncoding ?? ""
            let json = """
            {"responseData":{"match":1.0,"translatedText":"Hallo Welt","detectedLanguage":"english"},"responseStatus":200}
            """
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let res = try await engine.translate(query: "Hello world", source: nil, target: "de")
        XCTAssertTrue(capturedQuery.contains("langpair=Autodetect|de"))
        XCTAssertEqual(res.translatedText, "Hallo Welt")
        XCTAssertEqual(res.detectedLanguage, "english")
    }

    func testYandexEngine() async throws {
        let engine = YandexEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        let langs = try await engine.getLanguages()
        XCTAssertTrue(langs.count >= 90)

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("{\"code\":200,\"lang\":\"en-de\",\"text\":[\"Hallo\"]}", url: req.url!)
        }
        let res = try await engine.translate(query: "Hello", source: "en", target: "de")
        XCTAssertEqual(res.translatedText, "Hallo")
        XCTAssertEqual(res.detectedLanguage, "de")

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("{\"code\":200,\"lang\":\"en-de\",\"text\":[]}", url: req.url!)
        }
        do {
            _ = try await engine.translate(query: "Hello", source: "en", target: "de")
            XCTFail("Expected emptyTranslation")
        } catch let error as TranslationEngineError {
            XCTAssertEqual(error, .emptyTranslation)
        }
    }

    func testSimplyTranslateEngine() async throws {
        let engine = SimplyTranslateEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        var capturedQuery = ""
        MockURLProtocol.requestHandler = { req in
            capturedQuery = req.url?.query ?? ""
            let json = """
            {"source_language":"en","translated_text":"Hola","pronunciation":"o-la"}
            """
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let res = try await engine.translate(query: "Hello", source: "en", target: "es")
        XCTAssertTrue(capturedQuery.contains("engine=iciba"))
        XCTAssertTrue(capturedQuery.contains("from=en"))
        XCTAssertEqual(res.translatedText, "Hola")
        XCTAssertEqual(res.detectedLanguage, "en")
        XCTAssertEqual(res.transliterations, ["o-la"])

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("{\"en\":\"English\",\"es\":\"Spanish\"}", url: req.url!)
        }
        let langs = try await engine.getLanguages()
        XCTAssertEqual(langs.count, 2)
    }

    func testWikimediaMinTEngine() async throws {
        let engine = WikimediaMinTEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        var capturedPath = ""
        var capturedBody = ""
        MockURLProtocol.requestHandler = { req in
            capturedPath = req.url?.path ?? ""
            capturedBody = TestRequestHelper.bodyString(from: req)
            let json = """
            {"model":"mint","sourcelanguage":"en","targetlanguage":"de","translation":"Hallo","translationtime":0.2}
            """
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let res = try await engine.translate(query: "Hello", source: "en", target: "de")
        XCTAssertEqual(capturedPath, "/api/translate/en/de")
        XCTAssertTrue(capturedBody.contains("Hello"))
        XCTAssertEqual(res.translatedText, "Hallo")

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("{\"en\":{\"name\":\"English\"},\"de\":{\"name\":\"German\"}}", url: req.url!)
        }
        let langs = try await engine.getLanguages()
        XCTAssertEqual(Set(langs.map(\.code)), Set(["en", "de"]))
    }

    func testGlosbeEngine() async throws {
        let engine = GlosbeEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        var capturedURL = ""
        MockURLProtocol.requestHandler = { req in
            capturedURL = req.url?.absoluteString ?? ""
            return TestRequestHelper.ok("{\"input\":\"Hello\",\"translation\":\"Hallo\"}", url: req.url!)
        }
        let res = try await engine.translate(query: "Hello", source: "en", target: "de")
        XCTAssertTrue(capturedURL.contains("translateByLangDetect"))
        XCTAssertTrue(capturedURL.contains("sourceLang=en"))
        XCTAssertTrue(capturedURL.contains("targetLang=de"))
        XCTAssertEqual(res.translatedText, "Hallo")

        MockURLProtocol.requestHandler = { req in
            let json = """
            {"popularLanguages":[{"code":"en","iso693_3":"eng","name":"English","alternativeNames":[]}],"otherLanguages":[]}
            """
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let langs = try await engine.getLanguages()
        XCTAssertEqual(langs, [Language(code: "en", name: "English")])
    }

    func testApertiumEngine() async throws {
        let engine = ApertiumEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        var capturedBody = ""
        MockURLProtocol.requestHandler = { req in
            capturedBody = TestRequestHelper.bodyString(from: req)
            let json = """{"responseData":{"translatedText":"Hola"},"responseStatus":200}"""
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let res = try await engine.translate(query: "Hello", source: "en", target: "es")
        XCTAssertTrue(capturedBody.contains("eng|spa"))
        XCTAssertEqual(res.translatedText, "Hola")

        MockURLProtocol.requestHandler = { req in
            let json = """{"responseData":[{"sourceLanguage":"eng","targetLanguage":"spa"},{"sourceLanguage":"spa","targetLanguage":"cat"}]}"""
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let langs = try await engine.getLanguages()
        XCTAssertEqual(Set(langs.map(\.code)), Set(["en", "es", "ca"]))
    }

    func testOneRingEngine() async throws {
        let engine = OneRingEngine(settingsProvider: prefs, transport: transport)
        prefs.setApiUrl("https://onering.example.org", engineName: engine.name)
        prefs.setSelectedModel("libre_translate", engineName: engine.name)
        prefs.setApiKey("ring-key", engineName: engine.name)
        engine.createOrRecreate()

        var capturedURL: URL?
        MockURLProtocol.requestHandler = { req in
            capturedURL = req.url
            return TestRequestHelper.ok("{\"result\":\"Bonjour\",\"cache\":false}", url: req.url!)
        }
        let res = try await engine.translate(query: "Hello", source: "en", target: "fr")
        XCTAssertEqual(capturedURL?.host, "onering.example.org")
        let query = capturedURL?.query?.removingPercentEncoding ?? ""
        XCTAssertTrue(query.contains("translator_plugin=libre_translate"))
        XCTAssertTrue(query.contains("api_key=ring-key"))
        XCTAssertEqual(res.translatedText, "Bonjour")
    }

    func testPonsEngine() async throws {
        let engine = PonsEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("{\"sourceLanguage\":\"en\",\"targetLanguage\":\"de\",\"text\":\"Hallo\"}", url: req.url!)
        }
        let res = try await engine.translate(query: "Hello", source: "en", target: "de")
        XCTAssertEqual(res.translatedText, "Hallo")
        XCTAssertEqual(res.detectedLanguage, "en")

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("{\"languages\":{\"en\":{\"dir\":\"ltr\",\"display\":\"English\"}}}", url: req.url!)
        }
        let langs = try await engine.getLanguages()
        XCTAssertEqual(langs, [Language(code: "en", name: "English")])
    }

    func testLaraTranslateEngine() async throws {
        let engine = LaraTranslateEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        MockURLProtocol.requestHandler = { req in
            let json = """
            {"status":200,"content":{"source_language":"en","translation":"Hallo"}}
            """
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let res = try await engine.translate(query: "Hello", source: "en", target: "de")
        XCTAssertEqual(res.translatedText, "Hallo")
        XCTAssertEqual(res.detectedLanguage, "en")

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("{\"status\":500,\"content\":{\"source_language\":\"en\",\"translation\":\"\"}}", url: req.url!)
        }
        do {
            _ = try await engine.translate(query: "Hello", source: "en", target: "de")
            XCTFail("Expected error for status != 200")
        } catch {
            XCTAssertTrue(error is TranslationEngineError)
        }
    }

    func testIcibaEngineAndSignature() async throws {
        let engine = IcibaEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        let sig = engine.computeSignature(timestamp: "1700000000000")
        XCTAssertEqual(sig.count, 32)
        XCTAssertTrue(sig.allSatisfy { $0.isHexDigit })

        MockURLProtocol.requestHandler = { req in
            let json = """
            {"code":200,"msg":"ok","data":[{"err_no":0,"from":"en","out":"Hallo","text":"Hello","to":"de","ttsLan":1,"ttsLanFrom":2}]}
            """
            return TestRequestHelper.ok(json, url: req.url!)
        }
        let res = try await engine.translate(query: "Hello", source: "en", target: "de")
        XCTAssertEqual(res.translatedText, "Hallo")
        XCTAssertEqual(res.detectedLanguage, "en")

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("{\"en\":{\"en\":\"English\",\"de\":\"German\"}}", url: req.url!)
        }
        let langs = try await engine.getLanguages()
        XCTAssertEqual(Set(langs.map(\.code)), Set(["en", "de"]))
    }

    func testBingEngineScrapingAndTranslate() async throws {
        let engine = BingEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        let html = """
        <html>
        <div data-iid="translator.5023"></div>
        <script>
        var languageMapping = ["en","de","fr"];
        params_AbusePreventionHelper = [17000000,"abc123token",3600000];
        IG:"A1B2C3D4E5";
        </script>
        </html>
        """
        MockURLProtocol.requestHandler = { req in
            if req.url?.path == "/translator" {
                return TestRequestHelper.ok(html, url: req.url!)
            }
            let body = """
            [{"detectedLanguage":{"language":"en"},"translations":[{"text":"Hallo","to":"de"}],"usedLLM":false}]
            """
            return TestRequestHelper.ok(body, url: req.url!)
        }

        let langs = try await engine.getLanguages()
        XCTAssertEqual(Set(langs.map(\.code)), Set(["en", "de", "fr"]))

        let res = try await engine.translate(query: "Hello", source: nil, target: "de")
        XCTAssertEqual(res.translatedText, "Hallo")
        XCTAssertEqual(res.detectedLanguage, "en")
    }

    func testPapagoEngineScrapingAndTranslate() async throws {
        let engine = PapagoEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        let html = """
        var config = { \\"LANG_EN\\": 1, \\"LANG_KO\\": 2, \\"LANG_JA\\": 3, \\"LANG_FR\\": 4 };
        """
        MockURLProtocol.requestHandler = { req in
            if req.url?.path == "/api/text/translation" {
                let json = """
                {"delay":0,"delaySmt":0,"srcLangType":"en","tarLangType":"ko","translatedText":"Annyeong"}
                """
                return TestRequestHelper.ok(json, url: req.url!)
            }
            return TestRequestHelper.ok(html, url: req.url!)
        }

        let langs = try await engine.getLanguages()
        XCTAssertEqual(Set(langs.map(\.code)), Set(["en", "ko", "ja", "fr"]))

        let res = try await engine.translate(query: "Hello", source: nil, target: "ko")
        XCTAssertEqual(res.translatedText, "Annyeong")
        XCTAssertEqual(res.detectedLanguage, "en")
    }

    func testServerErrorAndDecodingErrorHandling() async {
        let engine = LibreTranslateEngine(settingsProvider: prefs, transport: transport)
        engine.createOrRecreate()

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.status(503, body: "Service Unavailable", url: req.url!)
        }
        do {
            _ = try await engine.translate(query: "hi", source: "en", target: "de")
            XCTFail("Expected server error")
        } catch let error as TranslationEngineError {
            if case .serverError(let code, _) = error {
                XCTAssertEqual(code, 503)
            } else {
                XCTFail("Unexpected error: \(error)")
            }
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.ok("not-json", url: req.url!)
        }
        do {
            _ = try await engine.translate(query: "hi", source: "en", target: "de")
            XCTFail("Expected decoding error")
        } catch let error as TranslationEngineError {
            if case .decodingError = error {
                // expected
            } else {
                XCTFail("Unexpected error: \(error)")
            }
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }
    }
}
