// Where the system symbols were laid out: the stand-in glyphs differ in shape from Apple's SF
// Symbols, so tools that compare a rendering with a capture can weigh those areas differently.

import Foundation

extension Runtime {
    /// The window frames of the painted views showing a system symbol (`Image(systemName:)`),
    /// after the last layout, in painting order.
    public func symbolFrames() -> [CGRect] {
        var frames: [CGRect] = []
        func walk(_ node: ViewNode) {
            if let image = node as? ImageNode, image.symbol != nil { frames.append(node.frameInRoot) }
            for child in node.structuralChildren { walk(child) }
        }
        walk(root)
        return frames
    }
}
