import SwiftUI
import AppKit
import UniformTypeIdentifiers
import ImageIO
import CoreImage

@main
struct EngravingApp: App {
    var body: some Scene {
        WindowGroup {
            BanknotesView().frame(minWidth: 1050, minHeight: 680)
        }
        .windowStyle(.hiddenTitleBar)
    }
}

private enum EngravingMode: String, CaseIterable, Identifiable {
    case twirl
    case pattern

    var id: Self { self }
    var title: String {
        switch self {
        case .twirl: "Twirl Engraving"
        case .pattern: "Pattern Engraving"
        }
    }
}

private struct EffectSettings: Equatable {
    var contrast = 100.0
    var brightness = 0.0
    var shadowAdjustment = 0.0
    var highlightAdjustment = 0.0
    var textureSize = 10.0
    var textureAngle = 45.0
    var mode = EngravingMode.pattern
    var twirlAngle = 100.0
    var textureZoom = 0.0
    var wavelength = 159.5
    var amplitude = 34.0
    var scaleHorizontal = 100.0
    var scaleVertical = 100.0
}

@MainActor
private final class BanknotesModel: ObservableObject {
    @Published var source: CGImage?
    @Published var sourceName = "image"
    @Published var preview: NSImage?
    @Published var settings = EffectSettings()
    @Published var isRendering = false
    @Published var message: String?
    private var renderTask: Task<Void, Never>?
    private var generation = 0

    func load(_ url: URL) {
        guard let image = NSImage(contentsOf: url),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            message = "This image could not be opened."
            return
        }
        source = cgImage
        sourceName = url.deletingPathExtension().lastPathComponent
        preview = nil
        schedulePreview()
    }

    func schedulePreview() {
        guard source != nil else { return }
        generation += 1
        let requestedGeneration = generation
        renderTask?.cancel()
        renderTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(220))
            guard let self, !Task.isCancelled, let source = self.source else { return }
            let settings = self.settings
            self.isRendering = true
            let output = await Task.detached(priority: .userInitiated) {
                BanknoteRenderer.render(source, settings: settings, previewLimit: 1350)
            }.value
            guard !Task.isCancelled, requestedGeneration == self.generation else { return }
            self.isRendering = false
            if let output {
                self.preview = NSImage(cgImage: output, size: NSSize(width: output.width, height: output.height))
                self.message = nil
            } else {
                self.message = "The preview could not be generated."
            }
        }
    }

    func save() {
        guard let source else { return }
        let settings = settings
        let suggestedName = "\(sourceName)_engraved.png"
        isRendering = true
        Task.detached(priority: .userInitiated) { [weak self] in
            let output = BanknoteRenderer.render(source, settings: settings, previewLimit: nil)
            await MainActor.run {
                guard let self else { return }
                self.isRendering = false
                guard let output else {
                    self.message = "The image could not be exported."
                    return
                }
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.png]
                panel.nameFieldStringValue = suggestedName
                panel.begin { response in
                    guard response == .OK, let url = panel.url,
                          let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
                    CGImageDestinationAddImage(destination, output, nil)
                    if !CGImageDestinationFinalize(destination) {
                        Task { @MainActor in self.message = "The image could not be saved." }
                    }
                }
            }
        }
    }
}

private struct BanknotesView: View {
    @StateObject private var model = BanknotesModel()
    @State private var isDropTargeted = false

    var body: some View {
        HStack(spacing: 0) {
            optionsPanel
                .frame(width: 290)
                .background(Color(red: 0.13, green: 0.145, blue: 0.16))
            Rectangle().fill(.white.opacity(0.08)).frame(width: 1)
            previewArea
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0.075, green: 0.085, blue: 0.10))
        }
        .preferredColorScheme(.dark)
        .onChange(of: model.settings) { _, _ in model.schedulePreview() }
        .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                Task { @MainActor in model.load(url) }
            }
            return true
        }
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 16).stroke(Color.cyan, style: StrokeStyle(lineWidth: 2, dash: [8])).padding(10).allowsHitTesting(false)
            }
        }
        .alert("Notice", isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })) {
            Button("OK", role: .cancel) { model.message = nil }
        } message: { Text(model.message ?? "") }
    }

    private var optionsPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("ENGRAVING").font(.system(size: 12, weight: .bold, design: .rounded)).tracking(2.4).foregroundStyle(.white.opacity(0.62))
                .padding(.bottom, 8)
            Text("Engraving").font(.system(size: 23, weight: .semibold)).padding(.bottom, 22)
            ScrollView {
                VStack(spacing: 14) {
                    optionGroup {
                        settingSlider("Contrast", value: $model.settings.contrast, range: 0...200, display: "%.0f", detail: "0–200 · default 100")
                        settingSlider("Brightness", value: $model.settings.brightness, range: -100...100, display: "%+.0f", detail: "−100 to +100 · default 0")
                        settingSlider("Shadow adjustment", value: $model.settings.shadowAdjustment, range: -200...200, display: "%+.0f%%", detail: "−200% to +200% · default 0%")
                        settingSlider("Highlight adjustment", value: $model.settings.highlightAdjustment, range: -200...200, display: "%+.0f%%", detail: "−200% to +200% · default 0%")
                    }
                    optionGroup {
                        HStack(spacing: 5) {
                            ForEach(EngravingMode.allCases) { mode in
                                Button {
                                    model.settings.mode = mode
                                } label: {
                                    Text(mode.title)
                                        .font(.system(size: 10, weight: .medium))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 7)
                                        .background(model.settings.mode == mode ? Color.teal.opacity(0.8) : Color.white.opacity(0.045))
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.bottom, 14)
                        switch model.settings.mode {
                        case .twirl:
                            settingSlider("Texture size", value: $model.settings.textureSize, range: 1...50, display: "%.0f", detail: "1–50 · default 10")
                            settingSlider("Texture angle", value: $model.settings.textureAngle, range: 0...90, display: "%.0f°", detail: "0° to 90° · default 45°")
                            settingSlider("Twirl angle", value: $model.settings.twirlAngle, range: -200...200, display: "%+.0f°", detail: "−200° to +200° · default +100°")
                        case .pattern:
                            settingSlider("Texture size", value: $model.settings.textureSize, range: 1...50, display: "%.0f", detail: "Line width and gap · default 10 px")
                            settingSlider("Texture zoom", value: $model.settings.textureZoom, range: -100...100, display: "%+.0f%%", detail: "−100% to +100% · default 0%")
                            settingSlider("Wavelength", value: $model.settings.wavelength, range: 1...500, display: "%.1f px", detail: "1–500 px · default 159.5 px")
                            settingSlider("Amplitude", value: $model.settings.amplitude, range: 0...200, display: "%.0f px", detail: "0–200 px · default 34 px")
                            settingSlider("Scale horizontal", value: $model.settings.scaleHorizontal, range: 0...100, display: "%.0f%%", detail: "0–100% · default 100%")
                            settingSlider("Scale vertical", value: $model.settings.scaleVertical, range: 0...100, display: "%.0f%%", detail: "0–100% · default 100%")
                        }
                    }
                    Text("Previews update automatically when you adjust a setting.")
                        .font(.system(size: 11)).foregroundStyle(.white.opacity(0.48)).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
        }
        .padding(20)
    }

    private func optionGroup<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .padding(14)
            .background {
                RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.035))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.075), lineWidth: 1))
            }
    }

    private func settingSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, display: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.88))
                Spacer()
                Text(String(format: display, value.wrappedValue)).font(.system(size: 12, design: .monospaced)).foregroundStyle(.teal)
            }
            Slider(value: value, in: range).tint(.teal)
            Text(detail).font(.system(size: 10)).foregroundStyle(.white.opacity(0.42))
        }
        .padding(.bottom, 14)
    }

    private var previewArea: some View {
        VStack(spacing: 0) {
            HStack {
                Text("IMAGE WORKSPACE").font(.system(size: 11, weight: .bold)).tracking(2).foregroundStyle(.white.opacity(0.50))
                Spacer()
                Button { chooseImage() } label: { Label("Choose image", systemImage: "photo") }
                    .buttonStyle(.bordered)
            }
            .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 16)

            HStack(spacing: 14) {
                imagePanel(title: "ORIGINAL", image: model.source.map { NSImage(cgImage: $0, size: NSSize(width: $0.width, height: $0.height)) }, emptyText: "Drop an image here or choose one")
                imagePanel(title: "PREVIEW", image: model.preview, emptyText: "The engraved preview will appear here")
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)

            HStack {
                if model.isRendering {
                    ProgressView().controlSize(.small).padding(.trailing, 6)
                    Text("Updating preview…").font(.system(size: 11)).foregroundStyle(.white.opacity(0.5))
                }
                Spacer()
                Button { model.save() } label: {
                    Label("Save PNG", systemImage: "square.and.arrow.down")
                        .font(.system(size: 13, weight: .semibold)).padding(.horizontal, 10).padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent).tint(Color(red: 0.04, green: 0.52, blue: 0.53))
                .disabled(model.source == nil || model.isRendering)
            }
            .padding(.horizontal, 22).padding(.bottom, 20)
        }
    }

    private func imagePanel(title: String, image: NSImage?, emptyText: String) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(title).font(.system(size: 10, weight: .bold)).tracking(1.7).foregroundStyle(.white.opacity(0.55))
                Spacer()
                if image != nil { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green.opacity(0.8)) }
            }
            .padding(12)
            ZStack {
                Color(red: 0.045, green: 0.055, blue: 0.065)
                if let image {
                    Image(nsImage: image).resizable().aspectRatio(contentMode: .fit).padding(10)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: title == "ORIGINAL" ? "photo.badge.plus" : "circle.lefthalf.filled")
                            .font(.system(size: 30, weight: .light)).foregroundStyle(.white.opacity(0.30))
                        Text(emptyText).font(.system(size: 12)).foregroundStyle(.white.opacity(0.5)).multilineTextAlignment(.center)
                        if title == "ORIGINAL" {
                            Button("Choose image…") { chooseImage() }.buttonStyle(.borderedProminent).tint(.teal).padding(.top, 4)
                        }
                    }
                    .padding(20)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
        .background(Color.white.opacity(0.035))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.075), lineWidth: 1))
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.begin { response in if response == .OK, let url = panel.url { model.load(url) } }
    }
}

private enum BanknoteRenderer {
    private static let ciContext = CIContext()

    static func render(_ input: CGImage, settings: EffectSettings, previewLimit: Int?) -> CGImage? {
        let ratio = previewLimit.map { min(1.0, Double($0) / Double(max(input.width, input.height))) } ?? 1.0
        let width = max(1, Int((Double(input.width) * ratio).rounded()))
        let height = max(1, Int((Double(input.height) * ratio).rounded()))
        let bytesPerRow = width * 4
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(input, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = context.data else { return nil }
        let pixels = data.bindMemory(to: UInt8.self, capacity: width * height * 4)
        let pixelCount = width * height
        var gray = [UInt8](repeating: 0, count: pixelCount)
        var alpha = [UInt8](repeating: 0, count: pixelCount)
        // Contrast remains neutral at 50. The 0–100 response is unchanged;
        // above 100 it now rises nonlinearly to a much stronger 17x at 200.
        let contrast: Double
        if settings.contrast > 100 {
            let extra = settings.contrast - 100.0
            contrast = 3.0 + extra * 0.11 + extra * extra * 0.0003
        } else if settings.contrast >= 50 {
            contrast = 1.0 + (settings.contrast - 50.0) * 0.04
        } else {
            contrast = max(0.1, 1.0 - (50.0 - settings.contrast) * 0.018)
        }
        // Double the previous brightness gain without changing the displayed value.
        let brightness = settings.brightness * 5.1
        // A 200% local correction must be able to recover tones that the global
        // contrast stage has already pushed close to black or white.
        let shadowAmount = settings.shadowAdjustment / 200.0 * 510.0
        // Match the common Shadows/Highlights convention: positive highlight
        // recovery pulls bright tones down to reveal detail.
        let highlightAmount = -settings.highlightAdjustment / 200.0 * 510.0
        for i in 0..<pixelCount {
            let p = i * 4
            let luminance = 0.2126 * Double(pixels[p]) + 0.7152 * Double(pixels[p + 1]) + 0.0722 * Double(pixels[p + 2])
            let globallyAdjusted = (luminance - 127.5) * contrast + 127.5 + brightness
            let sourceTone = luminance / 255.0
            let shadowMask = pow(max(0.0, min(1.0, (0.68 - sourceTone) / 0.68)), 2.0)
            let highlightMask = pow(max(0.0, min(1.0, (sourceTone - 0.32) / 0.68)), 2.0)
            let localAdjustment = shadowAmount * shadowMask + highlightAmount * highlightMask
            let adjusted = max(0, min(255, globallyAdjusted + localAdjustment))
            gray[i] = UInt8(adjusted.rounded())
            alpha[i] = pixels[p + 3]
        }

        if settings.mode == .pattern {
            return renderPattern(width: width, height: height, ratio: ratio, gray: gray, alpha: alpha, settings: settings, colorSpace: colorSpace)
        }

        let cell = max(1.0, settings.textureSize * ratio)
        let dotRadius = cell * sqrt(0.5 / Double.pi)
        let centerX = Double(width) * 0.5
        let centerY = Double(height) * 0.5
        let twirlRadius = hypot(Double(width), Double(height))
        let twirlAngle = settings.twirlAngle * Double.pi / 180.0
        // A Twirl can pull source pixels in from outside the original canvas.
        // Extend the periodic screen far enough that the filter never samples
        // empty pixels, then crop the warped layer back to the photo bounds.
        let absoluteTwirl = min(abs(twirlAngle), 200.0 * Double.pi / 180.0)
        var maximumShift = 0.0
        for sample in 0...256 {
            let radialFraction = Double(sample) / 256.0
            let localAngle = absoluteTwirl * (1.0 - radialFraction)
            maximumShift = max(maximumShift, 2.0 * radialFraction * sin(localAngle * 0.5))
        }
        let padding = Int(ceil(min(twirlRadius, twirlRadius * maximumShift * 1.25) + max(2.0, cell * 2.0)))
        let patternWidth = width + padding * 2
        let patternHeight = height + padding * 2
        let patternBytesPerRow = patternWidth * 4
        let patternPixelCount = patternWidth * patternHeight
        let textureAngle = settings.textureAngle * Double.pi / 180.0
        let textureCos = cos(textureAngle)
        let textureSin = sin(textureAngle)
        var pattern = [UInt8](repeating: 255, count: patternPixelCount * 4)

        // Build the halftone as a real image first. Twirl is applied to this
        // layer with Core Image so it follows the same radial pixel-warp model
        // as a photo editor's Twirl filter, rather than a hand-written grid map.
        for py in 0..<patternHeight {
            let y = Double(py - padding) + 0.5
            for px in 0..<patternWidth {
                let x = Double(px - padding) + 0.5
                let u = x * textureCos + y * textureSin
                let v = -x * textureSin + y * textureCos
                let cellX = floor(u / cell)
                let cellY = floor(v / cell)
                let localU = u - (cellX + 0.5) * cell
                let localV = v - (cellY + 0.5) * cell
                let angleToEdge = atan2(localV, localU)
                let seed = cellX * 127.1 + cellY * 311.7
                let thorns = sin(angleToEdge * 9.0 + seed) * 0.65 + sin(angleToEdge * 17.0 - seed * 0.37) * 0.35
                let tornRadius = dotRadius * (1.0 + 0.22 * thorns)
                let distance = hypot(localU, localV)
                let coverage = max(0.0, min(1.0, tornRadius - distance + 0.5))
                let value = UInt8(((1.0 - coverage) * 255.0).rounded())
                let offset = (py * patternWidth + px) * 4
                pattern[offset] = value
                pattern[offset + 1] = value
                pattern[offset + 2] = value
            }
        }

        guard let patternContext = CGContext(data: &pattern, width: patternWidth, height: patternHeight, bitsPerComponent: 8, bytesPerRow: patternBytesPerRow, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let patternImage = patternContext.makeImage() else { return nil }
        guard let twirl = CIFilter(name: "CITwirlDistortion") else { return nil }
        twirl.setValue(CIImage(cgImage: patternImage), forKey: kCIInputImageKey)
        twirl.setValue(CIVector(x: centerX + Double(padding), y: centerY + Double(padding)), forKey: kCIInputCenterKey)
        twirl.setValue(twirlRadius, forKey: kCIInputRadiusKey)
        twirl.setValue(twirlAngle, forKey: kCIInputAngleKey)
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        let cropBounds = CGRect(x: padding, y: padding, width: width, height: height)
        guard let twirled = (twirl.value(forKey: kCIOutputImageKey) as? CIImage)?.cropped(to: cropBounds),
              let twirledImage = Self.ciContext.createCGImage(twirled, from: cropBounds),
              let patternReadback = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        patternReadback.interpolationQuality = .none
        patternReadback.draw(twirledImage, in: bounds)
        guard let warpedData = patternReadback.data else { return nil }
        let warpedPattern = warpedData.bindMemory(to: UInt8.self, capacity: pixelCount * 4)

        var output = [UInt8](repeating: 0, count: pixelCount * 4)

        for i in 0..<pixelCount {
            let offset = i * 4
            // One-pixel antialiasing on the dot edge gives Hard Mix a
            // transitional band where the adjusted photo can affect ink.
            let b = Int(warpedPattern[offset])
            let a = Int(gray[i])
            let hardMix: UInt8 = a + b >= 255 ? 255 : 0
            let posterized: UInt8 = hardMix >= 128 ? 255 : 0
            let premultiplied = UInt8(Int(posterized) * Int(alpha[i]) / 255)
            output[offset] = premultiplied
            output[offset + 1] = premultiplied
            output[offset + 2] = premultiplied
            output[offset + 3] = alpha[i]
        }

        guard let resultContext = CGContext(data: &output, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        return resultContext.makeImage()
    }

    private static func renderPattern(width: Int, height: Int, ratio: Double, gray: [UInt8], alpha: [UInt8], settings: EffectSettings, colorSpace: CGColorSpace) -> CGImage? {
        let lineSize = max(1.0, settings.textureSize * ratio)
        let zoom = pow(2.0, settings.textureZoom / 100.0)
        let centerX = Double(width) * 0.5
        let centerY = Double(height) * 0.5
        let amplitude = settings.amplitude * ratio
        let maximumDisplacement = amplitude * settings.scaleVertical / 100.0
        let wavePadding = Int(ceil(maximumDisplacement * zoom + lineSize * zoom + 2.0))
        let patternWidth = width + wavePadding * 2
        let patternHeight = height + wavePadding * 2
        let patternBytesPerRow = patternWidth * 4
        let patternPixelCount = patternWidth * patternHeight
        let wavelength = max(1.0, settings.wavelength * ratio)
        let horizontalScale = settings.scaleHorizontal / 100.0
        let verticalScale = settings.scaleVertical / 100.0
        let xCoordinates = (0..<patternWidth).map { (Double($0 - wavePadding) + 0.5 - centerX) / zoom + centerX }
        let yCoordinates = (0..<patternHeight).map { (Double($0 - wavePadding) + 0.5 - centerY) / zoom + centerY }
        var pattern = [UInt8](repeating: 255, count: patternPixelCount * 4)

        // The procedural layer is extended beyond the photo before applying
        // the sine displacement, matching the expanded-canvas Wave workflow.
        for py in 0..<patternHeight {
            let y = yCoordinates[py]
            for px in 0..<patternWidth {
                let x = xCoordinates[px]
                let wavePhase = 2.0 * Double.pi * (x - centerX) * horizontalScale / wavelength
                let warpedY = y + amplitude * verticalScale * sin(wavePhase)

                // Texture size sets both the black line width and the white
                // gap, so each repeating period is twice the selected value.
                let period = lineSize * 2.0
                var phase = warpedY.truncatingRemainder(dividingBy: period)
                if phase < 0 { phase += period }
                let distanceToLineCenter = min(phase, period - phase)
                let coverage = max(0.0, min(1.0, lineSize * 0.5 + 0.5 - distanceToLineCenter))
                let value = UInt8(((1.0 - coverage) * 255.0).rounded())
                let offset = (py * patternWidth + px) * 4
                pattern[offset] = value
                pattern[offset + 1] = value
                pattern[offset + 2] = value
            }
        }

        guard let patternContext = CGContext(data: &pattern, width: patternWidth, height: patternHeight, bitsPerComponent: 8, bytesPerRow: patternBytesPerRow, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let patternImage = patternContext.makeImage() else { return nil }
        guard let patternReadback = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        patternReadback.interpolationQuality = .none
        patternReadback.draw(patternImage, in: CGRect(x: -wavePadding, y: -wavePadding, width: patternWidth, height: patternHeight))
        guard let patternData = patternReadback.data else { return nil }
        let patternPixels = patternData.bindMemory(to: UInt8.self, capacity: width * height * 4)
        var output = [UInt8](repeating: 0, count: width * height * 4)

        for i in 0..<(width * height) {
            let offset = i * 4
            let hardMix: UInt8 = Int(gray[i]) + Int(patternPixels[offset]) >= 255 ? 255 : 0
            let result = UInt8(Int(hardMix) * Int(alpha[i]) / 255)
            output[offset] = result
            output[offset + 1] = result
            output[offset + 2] = result
            output[offset + 3] = alpha[i]
        }

        guard let resultContext = CGContext(data: &output, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        return resultContext.makeImage()
    }
}
