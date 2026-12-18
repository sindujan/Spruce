// Checks a Sparkle update before it is published, the way Spruce will check it after downloading:
//   swift scripts/check-update.swift build/Spruce.app build/Spruce-<version>.dmg build/appcast.xml
// - the feed's embedded EdDSA signature is valid for the app's SUPublicEDKey (SURequireSignedFeed);
// - the feed names the app's bundle identifier (SURequireFeedBundleIdentifier);
// - the item's build number and file size match the app and the DMG;
// - the DMG's EdDSA signature in the feed is valid for SUPublicEDKey (SUVerifyUpdateBeforeExtraction).
// Exits non-zero, saying why, if anything doesn't match.
import CryptoKit
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("✗ \(message)\n".utf8))
    exit(1)
}

let args = CommandLine.arguments
guard args.count == 4 else { fail("usage: check-update.swift <Spruce.app> <dmg> <appcast.xml>") }
let app = URL(fileURLWithPath: args[1]), dmg = URL(fileURLWithPath: args[2]), feed = URL(fileURLWithPath: args[3])

guard let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")) as? [String: Any],
      let keyString = info["SUPublicEDKey"] as? String,
      let keyData = Data(base64Encoded: keyString),
      let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData),
      let bundleID = info["CFBundleIdentifier"] as? String,
      let build = info["CFBundleVersion"] as? String
else { fail("\(app.path): missing or invalid SUPublicEDKey, CFBundleIdentifier or CFBundleVersion") }

// 1. Feed signature: Sparkle appends "<!-- sparkle-signatures:\nedSignature: …\nlength: …\n-->\n" and signs what comes before it.
guard let feedData = try? Data(contentsOf: feed) else { fail("can't read \(feed.path)") }
let marker = Data("<!-- sparkle-signatures:".utf8)
guard let markerRange = feedData.range(of: marker, options: .backwards) else { fail("the feed is not signed") }
let content = feedData[..<markerRange.lowerBound]
let block = String(decoding: feedData[markerRange.lowerBound...], as: UTF8.self)
func field(_ name: String, in text: String) -> String? {
    text.split(separator: "\n").first { $0.hasPrefix("\(name): ") }.map { String($0.dropFirst(name.count + 2)) }
}
guard let feedSig = field("edSignature", in: block).flatMap({ Data(base64Encoded: $0) }),
      field("length", in: block) == String(content.count),
      publicKey.isValidSignature(feedSig, for: content)
else { fail("the feed's signature doesn't match SUPublicEDKey") }

// 2. Feed contents.
guard let doc = try? XMLDocument(data: Data(content)) else { fail("the feed is not valid XML") }
func nodes(_ xpath: String) -> [XMLNode] { (try? doc.nodes(forXPath: xpath)) ?? [] }
guard nodes("/rss/channel/*[local-name()='bundleIdentifier']").map(\.stringValue) == [bundleID]
else { fail("the feed doesn't name \(bundleID)") }
let items = nodes("/rss/channel/item")
guard items.count == 1, let item = items.first as? XMLElement else { fail("the feed should have exactly one item") }
guard item.elements(forLocalName: "version", uri: "http://www.andymatuschak.org/xml-namespaces/sparkle").first?.stringValue == build
else { fail("the feed's sparkle:version isn't the app's build \(build)") }
guard let enclosure = item.elements(forName: "enclosure").first,
      let sigString = enclosure.attribute(forLocalName: "edSignature", uri: "http://www.andymatuschak.org/xml-namespaces/sparkle")?.stringValue,
      let sig = Data(base64Encoded: sigString),
      let length = enclosure.attribute(forName: "length")?.stringValue,
      let url = enclosure.attribute(forName: "url")?.stringValue
else { fail("the feed's enclosure is missing url, length or sparkle:edSignature") }

// 3. The DMG.
guard let dmgData = try? Data(contentsOf: dmg, options: .mappedIfSafe) else { fail("can't read \(dmg.path)") }
guard String(dmgData.count) == length else { fail("the feed's length \(length) isn't the DMG's size \(dmgData.count)") }
guard url.hasSuffix("/" + dmg.lastPathComponent) else { fail("the feed's download address \(url) isn't for \(dmg.lastPathComponent)") }
guard publicKey.isValidSignature(sig, for: dmgData) else { fail("the DMG's signature doesn't match SUPublicEDKey") }

print("  feed signed, \(bundleID) build \(build), \(dmg.lastPathComponent) signed, \(url)")
