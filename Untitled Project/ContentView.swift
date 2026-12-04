import SwiftUI

struct ContentView: View {
    @State private var vpn = VPNManager()
    @State private var session = SessionStore()

    var body: some View {
        ConnectView(vpn: vpn, session: session)
    }
}

#Preview {
    ContentView()
}