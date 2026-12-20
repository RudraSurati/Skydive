import SwiftUI

/// Chat window: minimal black theme — solid black surface, monochrome
/// bubbles, hairline separators (same close-button chrome as the camera
/// window). Sending appends your message; a hardcoded "message sent" reply
/// arrives after an animated typing indicator.
struct ChatWindowView: View {
    let close: () -> Void

    @State private var input: String = ""
    @State private var messages: [ChatMessage] = []
    @State private var isReplying = false
    @State private var appeared = false

    private struct ChatMessage: Identifiable {
        let id = UUID()
        let text: String
        let isSent: Bool
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
                dragStrip
                messagesList
                bottomBar
            }

            closeButton
        }
        .frame(minWidth: 320, minHeight: 320)
        .background(Color.black)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .scaleEffect(appeared ? 1 : 0.94)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
                appeared = true
            }
        }
    }

    // MARK: - Drag strip

    /// Invisible draggable strip across the top: dragging anywhere here
    /// moves the window. It also leaves headroom so the first message
    /// starts below the close button.
    private var dragStrip: some View {
        ZStack {
            Color.clear
            CameraWindowDragSurface()
        }
        .frame(height: 48)
    }

    // MARK: - Messages

    private var messagesList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(messages) { message in
                        bubble(for: message)
                    }

                    if isReplying {
                        typingIndicator
                            .transition(.asymmetric(
                                insertion: .scale(scale: 0.6, anchor: .leading).combined(with: .opacity),
                                removal: .opacity
                            ))
                    }

                    Color.clear
                        .frame(height: 1)
                        .id("bottom")
                }
                .padding(12)
            }
            .onChange(of: messages.count) { _, _ in
                scrollToBottom(proxy)
            }
            .onChange(of: isReplying) { _, _ in
                scrollToBottom(proxy)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func bubble(for message: ChatMessage) -> some View {
        HStack {
            if message.isSent { Spacer(minLength: 48) }
            Text(message.text)
                .font(.system(size: 13))
                .foregroundStyle(message.isSent ? Color.black : Color.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    message.isSent ? Color.white : Color(red: 0.11, green: 0.11, blue: 0.12),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
            if !message.isSent { Spacer(minLength: 48) }
        }
        .transition(.asymmetric(
            insertion: .scale(scale: 0.7, anchor: message.isSent ? .trailing : .leading)
                .combined(with: .opacity)
                .combined(with: .offset(y: 8)),
            removal: .opacity
        ))
    }

    private var typingIndicator: some View {
        HStack {
            TypingDots()
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    Color(red: 0.11, green: 0.11, blue: 0.12),
                    in: Capsule()
                )
            Spacer(minLength: 48)
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
            proxy.scrollTo("bottom", anchor: .bottom)
        }
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        HStack(spacing: 8) {
            TextField("Message…", text: $input)
                .textFieldStyle(.plain)
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    Color(red: 0.10, green: 0.10, blue: 0.11),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .onSubmit(send)

            Button(action: send) {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 32, height: 32)
                    .background(Color.white, in: Circle())
                    .scaleEffect(input.trimmingCharacters(in: .whitespaces).isEmpty ? 0.9 : 1)
                    .opacity(input.trimmingCharacters(in: .whitespaces).isEmpty ? 0.4 : 1)
            }
            .buttonStyle(.plain)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: input)
            .help("Send")
        }
        .padding(10)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 0.5)
        }
    }

    private var closeButton: some View {
        Button(action: close) {
            Image(systemName: "xmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(.black.opacity(0.55), in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .help("Close")
        .padding(12)
    }

    // MARK: - Send (hardcoded reply for now)

    private func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isReplying else { return }
        input = ""

        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            messages.append(ChatMessage(text: text, isSent: true))
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            isReplying = true
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                isReplying = false
            }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                messages.append(ChatMessage(text: "message sent", isSent: false))
            }
        }
    }
}

/// Three bouncing dots shown while the hardcoded reply is "arriving".
private struct TypingDots: View {
    @State private var bouncing = false

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(Color.white.opacity(0.75))
                    .frame(width: 6, height: 6)
                    .offset(y: bouncing ? -3 : 0)
                    .animation(
                        .easeInOut(duration: 0.35)
                            .repeatForever(autoreverses: true)
                            .delay(Double(index) * 0.15),
                        value: bouncing
                    )
            }
        }
        .onAppear { bouncing = true }
    }
}
