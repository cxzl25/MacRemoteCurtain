// Synthetic snapshots only. Compile with Sources/UUDetection.swift, without the app's main.swift.
import Foundation

let server: NSNumber = 42
let active: [String: Any] = [
  "Process Name": "UURemoteServer", "AssertName": "UURemote Disable Display Sleep",
  "AssertType": "PreventUserIdleDisplaySleep", "AssertLevel": NSNumber(value: 255)
]
let wake = active.merging(["AssertName": "Wake Up Display", "AssertType": "UserIsActive"]) { _, new in new }

func matches(_ items: [[String: Any]]) -> Bool {
  hasUUDisplayAssertion(for: [42], in: [server: items])
}

precondition(matches([wake, active]))
precondition(!matches([wake]))
precondition(!matches([]))
precondition(!hasUUDisplayAssertion(for: [42], in: nil))
precondition(!hasUUDisplayAssertion(for: [7], in: [server: [active]]))
precondition(hasUUDisplayAssertion(for: [7, 42], in: [server: [active]]))
for key in active.keys {
  var incomplete = active
  incomplete[key] = nil
  precondition(!matches([incomplete]), "Missing \(key)")
}
for (key, value) in ["Process Name": "UURemote", "AssertName": "Wake Up Display",
                     "AssertType": "UserIsActive", "AssertLevel": 0] as [String: Any] {
  var other = active
  other[key] = value
  precondition(!matches([other]), "Unexpected \(key)")
}

// The same UDP count can mean an idle host, an active desktop or a lingering wake request.
let idle = UUSample(udp: 1, tcp: 1, displayAssertion: matches([]))
let session = UUSample(udp: 1, tcp: 5, displayAssertion: matches([active]))
let disconnected = UUSample(udp: 1, tcp: 5, displayAssertion: matches([wake]))
precondition(!idle.isActive(after: idle))
precondition(session.isActive(after: idle))
precondition(session.isActive(after: session))
precondition(!disconnected.isActive(after: session))

// Keep the two consecutive UDP checks, including when the assertion disappears.
let busy = UUSample(udp: 3, tcp: 1, displayAssertion: false)
let both = UUSample(udp: 3, tcp: 1, displayAssertion: true)
let below = UUSample(udp: 2, tcp: 5, displayAssertion: false)
precondition(!busy.isActive(after: nil))
precondition(!busy.isActive(after: below))
precondition(!below.isActive(after: busy))
precondition(busy.isActive(after: busy))
precondition(busy.isActive(after: both))
precondition(session.isActive(after: busy))
precondition(!busy.isActive(after: session))
print("UU detection tests passed")
