// TEMPORARY: an app with nothing in it, to compare with.
import SwiftUI

@main
struct Mini: App {
    init() { Beats.start() }
    var body: some Scene { WindowGroup { Text("mini").font(.largeTitle) } }
}
