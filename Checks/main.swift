import Core
import Foundation
let a = CommandLine.arguments
if let s = ProcessInfo.processInfo.environment["GAMES"] { Host.base = s }
switch a.count > 1 ? a[1] : "" {
case "parity": parity(a[2])
case "bots": bots()
case "arcade": arcadeChecks(a[2])
case "lens": lensChecks()
case "seat": seat(a[2], a[3], a.count > 4 && a[4] == "new", a.count > 5 ? Double(a[5])! : 0.25)
default: print("parity FILE | bots")
}
