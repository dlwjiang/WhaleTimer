import WidgetKit
import SwiftUI

@main
struct BankeWidgetsBundle: WidgetBundle {
    var body: some Widget {
        BankeTimerWidget()
        BankeLiveActivity()
        if #available(iOS 18.0, *) {
            BankeControlWidget()
        }
    }
}
