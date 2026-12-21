import CryptoKit
import Foundation

let plist = NSDictionary(contentsOfFile:"Info.plist")!
let key = try Curve25519.Signing.PublicKey(rawRepresentation: Data(base64Encoded:plist["SUPublicEDKey"] as! String)!)
let xml = try String(contentsOfFile:"build/appcast.xml",encoding:.utf8)
let archive = try Data(contentsOf:URL(fileURLWithPath:"build/Dispatch-universal.zip"))
let signature = xml.components(separatedBy:"sparkle:edSignature=\"")[1].components(separatedBy:"\"")[0]
guard let sig = Data(base64Encoded:signature), key.isValidSignature(sig,for:archive), xml.contains("length=\"\(archive.count)\"") else {
    fatalError("Invalid archive signature or length")
}
print("Archive signature matches Dispatch’s embedded public key")
let parts = xml.components(separatedBy:"<!-- sparkle-signatures:")
guard parts.count == 2, let value = parts.last?.components(separatedBy:"edSignature: ").last?.split(separator:"\n").first,
      let feedSignature = Data(base64Encoded:String(value)), let payload = parts.first?.data(using:.utf8),
      parts[1].contains("length: \(payload.count)\n"),
      key.isValidSignature(feedSignature,for:payload) else {
    fatalError("Invalid feed signature")
}
print("Signed feed verified")
