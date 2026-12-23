import Foundation
import ModelIO
import simd

/// USDZ modelini 3D baskı için ikili STL dosyasına çevirir.
/// Object Capture metre ve Y-yukarı, dilimleyiciler milimetre ve Z-yukarı kullanır.
enum STLExporter {
    enum ExportError: Error {
        case emptyModel
    }

    static func export(usdz: URL, to destination: URL) throws {
        let asset = MDLAsset(url: usdz)
        let meshes = asset.childObjects(of: MDLMesh.self).compactMap { $0 as? MDLMesh }

        var triangles = Data()
        var count: UInt32 = 0

        for mesh in meshes {
            guard let positions = mesh.vertexAttributeData(
                forAttributeNamed: MDLVertexAttributePosition,
                as: .float3
            ) else { continue }

            let transform = MDLTransform.globalTransform(with: mesh, atTime: 0)

            func vertex(_ index: UInt32) -> SIMD3<Float> {
                let p = positions.dataStart
                    .advanced(by: Int(index) * positions.stride)
                    .assumingMemoryBound(to: Float.self)
                let world = transform * SIMD4<Float>(p[0], p[1], p[2], 1)
                return SIMD3<Float>(world.x, -world.z, world.y) * 1000
            }

            for case let original as MDLSubmesh in mesh.submeshes ?? [] {
                let submesh: MDLSubmesh
                if original.geometryType == .triangles {
                    submesh = original
                } else if let converted = MDLSubmesh(
                    mdlSubmesh: original,
                    indexType: .uInt32,
                    geometryType: .triangles
                ) {
                    submesh = converted
                } else {
                    continue
                }

                let map = submesh.indexBuffer(asIndexType: .uInt32).map()
                let indices = map.bytes.assumingMemoryBound(to: UInt32.self)
                let usable = submesh.indexCount - submesh.indexCount % 3

                for i in stride(from: 0, to: usable, by: 3) {
                    let a = vertex(indices[i])
                    let b = vertex(indices[i + 1])
                    let c = vertex(indices[i + 2])
                    let cross = simd_cross(b - a, c - a)
                    let length = simd_length(cross)
                    if length == 0 { continue }

                    append(cross / length, to: &triangles)
                    append(a, to: &triangles)
                    append(b, to: &triangles)
                    append(c, to: &triangles)
                    append(UInt16(0), to: &triangles)
                    count += 1
                }
            }
        }

        guard count > 0 else { throw ExportError.emptyModel }

        // İkili STL: 80 bayt başlık + üçgen sayısı + üçgen başına 50 bayt.
        var file = Data(count: 80)
        append(count, to: &file)
        file.append(triangles)
        try file.write(to: destination, options: .atomic)
    }

    private static func append(_ v: SIMD3<Float>, to data: inout Data) {
        append(v.x.bitPattern, to: &data)
        append(v.y.bitPattern, to: &data)
        append(v.z.bitPattern, to: &data)
    }

    private static func append<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
    }
}
