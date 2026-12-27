// Turns a folder of photos taken all the way round one object into a model, with the scanner built into macOS.
// server.py compiles and runs this: scan <photos folder> <output .usdz or folder> <triangles>
import Foundation
import RealityKit

@main struct Scan {
	static func say(_ words: String) {
		print(words)
		fflush(stdout)
	}

	static func main() async {
		guard PhotogrammetrySession.isSupported else {
			say("error This Mac cannot scan. It needs Apple silicon, or a graphics card with ray tracing.")
			exit(1)
		}
		let args = CommandLine.arguments
		var settings = PhotogrammetrySession.Configuration()
		settings.sampleOrdering = .unordered
		settings.isObjectMaskingEnabled = args.count > 4 ? args[4] == "mask" : true  // leave out the background
		settings.customDetailSpecification.maximumPolygonCount = UInt(args[3]) ?? 1500
		settings.customDetailSpecification.maximumTextureDimension = .oneK
		settings.customDetailSpecification.outputTextureMaps = [.diffuseColor]
		do {
			let session = try PhotogrammetrySession(input: URL(fileURLWithPath: args[1], isDirectory: true), configuration: settings)
			let out = URL(fileURLWithPath: args[2], isDirectory: true)
			try session.process(requests: [.modelFile(url: out, detail: .custom)])
			var failed = false
			for try await output in session.outputs {
				switch output {
				case .requestProgress(_, let part): say("progress \(Int(part * 100))")
				case .requestComplete: say("made")
				case .requestError(_, let why): say("error \(why.localizedDescription)"); failed = true
				case .invalidSample(let id, let why): say("note Photo \(id) was not used: \(why)")
				case .skippedSample(let id): say("note Photo \(id) was skipped")
				case .processingComplete: exit(failed ? 1 : 0)
				default: break
				}
			}
		} catch {
			say("error \(error.localizedDescription)")
			exit(1)
		}
	}
}
