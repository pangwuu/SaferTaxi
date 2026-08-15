import SwiftUI

struct SafeSlider: View {
    var onSwipeSuccess: () -> Void
    
    @State private var dragOffset: CGFloat = 0
    private let trackWidth: CGFloat = 300
    private let handleSize: CGFloat = 56
    private let trackHeight: CGFloat = 64
    private let handlePadding: CGFloat = 4
    
    private var maxDragOffset: CGFloat {
        trackWidth - handleSize - (handlePadding * 2)
    }
    
    private var progress: CGFloat {
        guard maxDragOffset > 0 else { return 0 }
        return dragOffset / maxDragOffset
    }
    
    var body: some View {
        ZStack(alignment: .leading) {
            // Opaque Track background (100% solid, no map bleed)
            Capsule()
                .fill(Color.panelBackground)
                .frame(width: trackWidth, height: trackHeight)
                .overlay(
                    Capsule()
                        .stroke(Color.green, lineWidth: 2)
                )
                .shadow(color: .black.opacity(0.5), radius: 8, x: 0, y: 4)
            
            // Progressive fill that covers text
            Capsule()
                .fill(Color.green.opacity(0.4))
                .frame(width: handleSize + dragOffset + handlePadding, height: trackHeight)
            
            // Label text — high-contrast green, fades as handle covers it
            Text("Slide to Confirm Safe")
                .font(.subheadline)
                .fontWeight(.black)
                .foregroundStyle(Color.green.opacity(max(0, 1.0 - progress * 1.5)))
                .frame(width: trackWidth)
                .multilineTextAlignment(.center)
            
            // Handle
            Circle()
                .fill(Color.green)
                .frame(width: handleSize, height: handleSize)
                .overlay(
                    Image(systemName: progress > 0.85 ? "checkmark" : "chevron.right.2")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                )
                .shadow(color: .green.opacity(0.3), radius: 6, x: 0, y: 2)
                .padding(.leading, handlePadding)
                .offset(x: dragOffset)
                .gesture(
                    DragGesture()
                        .onChanged { gesture in
                            let newX = max(0, min(gesture.translation.width, maxDragOffset))
                            dragOffset = newX
                        }
                        .onEnded { _ in
                            if dragOffset > maxDragOffset * 0.85 {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                    dragOffset = maxDragOffset
                                }
                                onSwipeSuccess()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                        dragOffset = 0
                                    }
                                }
                            } else {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                    dragOffset = 0
                                }
                            }
                        }
                )
        }
        .frame(width: trackWidth, height: trackHeight)
    }
}

struct ActiveDashboardView: View {
    var viewModel: AppViewModel
    
    var body: some View {
        HomeMapView(viewModel: viewModel)
    }
}
