import SwiftUI

struct MiniPlayerView: View {
    @EnvironmentObject private var model: AppModel
    @State private var hovering = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.background
            if model.settings.preferAudioOnly {
                VStack(spacing: 10) {
                    Image(systemName: "waveform")
                        .font(.system(size: 36, weight: .light))
                        .foregroundStyle(Theme.accent)
                    Text(model.nowPlaying?.title ?? "The Lot Radio")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                }
            } else {
                VideoSurface(player: model.player, gravity: .resizeAspect)
            }

            VStack {
                HStack {
                    Text(model.nowPlaying?.title ?? "The Lot Radio")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        model.hideMiniPlayer()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .padding(6)
                            .background(.black.opacity(0.45), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white)
                    .accessibilityLabel("Close mini player")
                }
                .padding(.horizontal, 10)
                .padding(.top, 8)
                Spacer()
            }
            .opacity(hovering ? 1 : 0.15)

            HStack(spacing: 14) {
                Button(action: model.togglePlayback) {
                    Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)

                Slider(value: Binding(
                    get: { model.volume },
                    set: { model.setVolume($0) }
                ), in: 0...1)
                .tint(Theme.accent)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
            .opacity(hovering ? 1 : 0)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
        .onHover { hovering = $0 }
        .animation(.easeInOut(duration: 0.2), value: hovering)
        .frame(minWidth: 280, minHeight: 158)
    }
}
