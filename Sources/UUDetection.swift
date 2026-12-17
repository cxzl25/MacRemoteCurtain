import Foundation
import IOKit.pwr_mgt

struct UUSample {
  var udp = 0, tcp = 0
  let displayAssertion: Bool
  var enoughUDP: Bool { udp >= 3 }

  /// UU 4.51 被控和空闲时都可能只有 1 个 UDP。仅靠套接字判断时，仍要求连续两次达标。
  func isActive(after previous: UUSample?) -> Bool {
    displayAssertion || (enoughUDP && previous?.enoughUDP == true)
  }
}

func copyPowerAssertions() -> NSDictionary? {
  var groups: Unmanaged<CFDictionary>?
  guard IOPMCopyAssertionsByProcess(&groups) == kIOReturnSuccess else { return nil }
  return groups?.takeRetainedValue() as NSDictionary?
}

/// 只看被控端进程的专用断言。断开后 “Wake Up Display” 仍可能保留数分钟。
func hasUUDisplayAssertion(for pids: [pid_t], in groups: NSDictionary?) -> Bool {
  for pid in pids {
    guard let items = groups?[NSNumber(value: pid)] as? [[String: Any]] else { continue }
    for item in items {
      if item["Process Name"] as? String == "UURemoteServer",
         item[kIOPMAssertionNameKey] as? String == "UURemote Disable Display Sleep",
         item[kIOPMAssertionTypeKey] as? String == kIOPMAssertPreventUserIdleDisplaySleep,
         let level = item[kIOPMAssertionLevelKey] as? Int, level > 0 { return true }
    }
  }
  return false
}
