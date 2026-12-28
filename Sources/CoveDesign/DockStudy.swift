#if DEBUG
import SwiftUI

/// Fixed local samples for reviewing density without requesting provider access.
private struct DockStudy: View {
    let expanded: Bool
    var height: CGFloat { expanded ? 76 : 50 }

    private func tile<Content: View>(_ aspect: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        content().frame(width: height * aspect, height: height).modifier(DockTile())
    }

    var body: some View {
        HStack(spacing: DockStyle.inset) {
            tile(1.65) {
                VStack(spacing: 1) {
                    Text("10:42").font(expanded ? .largeTitle : .title2).fontWeight(.semibold)
                    Text("Wed, Jun 17").font(.caption).foregroundStyle(.secondary)
                }
            }
            tile(expanded ? 2.9 : 1.5) {
                HStack {
                    Label("26°", systemImage: "sun.max.fill").font(.headline)
                    if expanded {
                        ForEach(["Thu", "Fri", "Sat"], id: \.self) { day in
                            VStack {
                                Text(day).foregroundStyle(.secondary)
                                Image(systemName: day == "Fri" ? "cloud.rain" : "cloud.sun")
                                Text(day == "Fri" ? "18°" : "22°")
                            }.font(.caption)
                        }
                    }
                }
            }
            tile(1) {
                Grid(horizontalSpacing: 3, verticalSpacing: 3) {
                    GridRow { Image(systemName: "safari.fill"); Image(systemName: "music.note") }
                    GridRow { Image(systemName: "map.fill"); Image(systemName: "folder.fill") }
                }.font(.system(size: expanded ? DockStyle.iconSize : 13)).foregroundStyle(.primary)
            }
            tile(1) {
                ZStack {
                    Circle().stroke(.secondary.opacity(0.25), lineWidth: 4)
                    Circle().trim(from: 0, to: 0.57).stroke(.green, style: .init(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("57").font(.headline)
                }.padding(9)
            }
            tile(3.9) {
                HStack {
                    Image(systemName: "waveform").padding(7).background(.indigo.gradient, in: .rect(cornerRadius: 8))
                    VStack(alignment: .leading) {
                        Text("Tidal").bold()
                        Text("West Pier").foregroundStyle(.secondary)
                        if expanded { ProgressView(value: 0.4) }
                    }.frame(width: expanded ? 108 : 60, alignment: .leading)
                    Image(systemName: "backward.fill")
                    Image(systemName: "play.fill")
                    Image(systemName: "forward.fill")
                }.font(.caption)
            }
        }
        .monospacedDigit()
        .padding(DockStyle.inset)
        .modifier(DockRail())
    }
}

#Preview("Dark · compact") {
    DockStudy(expanded: false).padding(32).background(.black).preferredColorScheme(.dark)
}

#Preview("Light · expanded") {
    DockStudy(expanded: true).padding(32).background(.white).preferredColorScheme(.light)
}

#Preview("Opaque and increased contrast") {
    VStack(spacing: 24) {
        DockStudy(expanded: false).environment(\.previewOpaqueRail, true)
        DockStudy(expanded: true).environment(\.previewStrongBorders, true)
    }.padding(40).background(.indigo.gradient)
}

#Preview("Colour · both densities") {
    VStack(spacing: 24) {
        DockStudy(expanded: false)
        DockStudy(expanded: true)
    }.padding(40).background(AngularGradient(colors: [.orange, .indigo, .teal, .pink, .orange], center: .center))
}
#endif
