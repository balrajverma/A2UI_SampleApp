import SwiftUI
import A2UICore

import A2UISwiftUI
import BasicCatalogSwiftUI

struct A2UISurfaceContainer: View {
    @ObservedObject var store: A2UISurfaceStore
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SurfaceGroupContent(group: store.processor.surfaceGroupModel)
            if let notice = store.notice {
                Text(notice).font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("surfaceNotice")
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SurfaceGroupContent: View {
    @ObservedObject var group: SurfaceGroupModel

    var body: some View {
        ForEach(group.surfacesMap.keys.sorted(), id: \.self) { key in
            if let surface = group.surfacesMap[key] {
                Surface(viewModel: surface, catalogs: BasicCatalogImplementation.allCatalogs)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
