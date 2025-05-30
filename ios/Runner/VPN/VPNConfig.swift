import Foundation
import Combine

class VPNConfig: ObservableObject {
    static let shared = VPNConfig()
    
    @Stored(key: "VPN.DisableMemoryLimit")
    var disableMemoryLimit: Bool = false
}
