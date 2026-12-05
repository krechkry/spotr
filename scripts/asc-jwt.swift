// Token (JWT ES256) pro App Store Connect API z klice v ~/.appstoreconnect/private_keys (klic neni v gitu).
// Pouziva scripts/beta-review.sh, vypise token na stdout, platny asi 18 minut.
import Foundation
import CryptoKit
let env = ProcessInfo.processInfo.environment
let kid = env["ASC_KEY_ID"]!, iss = env["ASC_ISSUER_ID"]!
let pem = try! String(contentsOfFile: NSString(string: "~/.appstoreconnect/private_keys/AuthKey_\(kid).p8").expandingTildeInPath, encoding: .utf8)
let key = try! P256.Signing.PrivateKey(pemRepresentation: pem)
func b64(_ d: Data) -> String { d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
let now = Int(Date().timeIntervalSince1970)
let header = try! JSONSerialization.data(withJSONObject: ["alg": "ES256", "kid": kid, "typ": "JWT"])
let payload = try! JSONSerialization.data(withJSONObject: ["iss": iss, "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"])
let input = b64(header) + "." + b64(payload)
let sig = try! key.signature(for: Data(input.utf8))
print(input + "." + b64(sig.rawRepresentation))
